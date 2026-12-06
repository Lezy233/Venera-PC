# Design

## Context

来源是用户安装的 JS 脚本（`comic_source/*.js`，source key = 文件名去扩展名）。本仓库只提供 JS API（`assets/init.js`）与解析器，不内置来源脚本。已安装的 `wnacg.js`（名称「紳士漫畫」）在 `loadInfo` 中返回：

```
tags: { 章節|頁數: [...], 分類: [...], 標籤: [...] }
uploader: <div.asTBcell.uwuinfo> 的上传者昵称
```

没有作者字段。App 侧因此出现了两处与「作者」有关的写法：

1. `ComicDetails.findAuthor()` 只扫描 `tags` 中 author 命名空间（`author/artist/作者/画师`），对 `wnacg` 恒为 `null`；
2. `lib/features/comic_details/actions.dart` 的 `_toFavoriteItem()` 在 `null` 时回退到 `uploader`，把上传者写成作者。

真实标题样本（来自本机历史库，均属该源）：

```
[べろせ][夜のがっこう鬼ごっこ！！]
[云呑めお] 魅恶ちる先生の诱惑 [中国翻译] [无修正] [DL版]
[無修正] 逆流茶会百合CG大合集
亜人ハーレム
```

可以看到「首个括号 = 作者」并非绝对：第三条的首括号是元数据，第四条完全没有括号。因此规则必须是**保守 + 可测试**的，而不是「取第一个方括号」。

## Decisions

### 1. 作者与上传者彻底分离

`uploader` 只允许出现在「上传者」位置的 UI（详情信息区已有的 `Uploader` 标签）。任何「author」字段（收藏项、阅读历史、更新检查、阅读器 author）MUST NOT 从 `uploader` 取值。删除 `_toFavoriteItem()` 中的 `comic.uploader` 回退，得到空作者也比得到错误作者好。

### 2. 单一入口 + 按来源注册的标题规则

新增 `lib/features/comic_source/source_author_rules.dart`：

```dart
typedef AuthorFromTitle = String? Function(String title);
const Map<String, AuthorFromTitle> sourceAuthorRules = {
  'wnacg': authorFromWnacgTitle,
};
String? deriveSourceAuthor(String sourceKey, String title);
```

`ComicDetails.findAuthor()` 改为：作者标签 > 已注册来源的标题规则 > `null`。这样收藏、详情副标题（`comic_page.dart` 的 `subTitle ?? findAuthor()`）、`actions.read()` 的 reader author、更新检查全部自动一致，不需要在四处各写一遍。

规则实现（`wnacg`）：

- 只匹配**标题开头**的一个或多个全/半角括号组（`[X]`、`［X］`），不匹配句中或句尾括号（`[中国翻译] [无修正] [DL版]` 属版本元数据）。
- 取第一个**不在黑名单**的括号组；黑名单至少覆盖：`無修正/无修正`、`無碼/无码`、`中国翻译/中文/漢化/汉化`、`DL版`、`全彩`、`翻譯/翻译`、`CG`、`漫画/漫畫`、`同人`、`モザイク`、`修正`。
- 长度约束：1–40 字符；纯数字/纯空白不算作者。
- 黑名单命中且没有后续候选 → 返回 `null`（宁可空，不误判）。因此 `[無修正] 逆流茶会百合CG大合集` 得到空作者，而不是「無修正」。
- 规则是纯函数，无 IO、无网络、无状态，便于表驱动测试。

### 3. 既有错误数据的纠正边界

已收藏条目的 `author` 可能已被写成上传者。纠正只在**用户触发的元数据刷新**（`favorite_metadata_update`）里做，条件三者同时成立才替换：

1. 该条目的 `author` 与本次来源返回的 `uploader` 完全相同（可证伪的旧错值）；
2. 本次 `findAuthor()` 给出了非空作者；
3. 来源仍是同一 source key。

不满足条件时保留原值；不做批量后台重写、不改用户手改过的作者（手改值与 uploader 不同，天然不会被命中）。理由：批量迁移风险高、不可回滚，而刷新是用户可见且可预期的动作。

### 4. 为什么不在来源脚本里修

`wnacg.js` 在用户数据目录（`.../comic_source/wnacg.js`），不属于本仓库；本仓库的契约是「来源可以只提供 uploader」。把提取放在 App 侧的好处是：来源脚本更新不会冲掉修复，且规则有仓库内测试。代价是 App 需要认识一个来源 key —— 用显式注册表限制影响面，并要求每个新注册项附带真实标题样本与反例测试（写进 tasks）。

### 5. 与既有作者契约的关系

`favorites/author-manual-order` 的分栏、独立排序、平台名称树都按 `author` 字符串工作；本 change 只改变进入这些结构的作者值，不改变结构。错误作者曾被用户手动归组的情况无法自动判别，本 change 不改动这些分组，只在元数据刷新命中条件时更新条目字段。

## Risks / Trade-offs

- [黑名单不可能穷尽，仍可能误判] → 规则取「首个非黑名单括号」并在无把握时返回空；用真实标题表驱动测试覆盖正例与反例；新误判通过追加黑名单条目 + 测试回归修复。
- [已有收藏的历史错误作者不会立即消失] → 明确边界：仅在用户触发刷新且条件成立时纠正；接受一段时间内旧数据仍在，换取零批量重写风险。
- [来源 key 注册表是隐式契约] → 只接受 `wnacg` 一项；新增来源必须在 design 里补样本与反例，不在实现里顺手扩展。
- [作者名含 `[` 或超长括号] → 长度与字符校验兜底，超限视为无作者。

## Migration Plan

无数据迁移、无设置项、无开关。仅新增纯函数与一处回退删除；已收藏数据在下次元数据刷新时按 §3 条件自愈。回滚方式：删除规则注册项并恢复 `_toFavoriteItem()` 的回退即可（不涉及持久化格式）。
