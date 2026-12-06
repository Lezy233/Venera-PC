# Delivery — source-author-from-title

## 1. 链路结论与行号（task 1.1 / 1.3）

误归属链路（可复现）：

1. 已安装来源脚本 `~/Projects/Venera-Next-sources/wnacg.js:8` `key = "wnacg"`（显示名 `name = "紳士漫畫"`，不作键）；
   `loadInfo`（同文件 `636-668`）只返回 `tags`（`頁數/分類/標籤`）与 `uploader`，**没有作者字段**。
2. `lib/features/comic_source/models.dart:271-278`（改前）`findAuthor()` 只遍历 `isAuthorNamespace()`
   （改前 `308-321`：`author/authors/artist/artists/作者/画师`）→ 对 `wnacg` 恒为 `null`。
3. `lib/features/comic_details/actions.dart:101`（改前）
   `author: comic.findAuthor() ?? comic.subTitle ?? comic.uploader ?? ''`
   是全仓库**唯一** uploader→author 回退，于是上传者昵称被写成收藏项 `author`。
4. `ComicDetails.sourceKey`（`models.dart:162`）由 `normalizeComicSourceComicDetails()`
   （`normalization.dart:120`）统一注入，来自 `source_comic_parser.dart:26-36` 的 `loadInfo` 归一化；
   收藏（`actions.dart` `comic.sourceKey`）、详情（`comic_page.dart:379`）、
   更新检查（`follow_updates_manager.dart:64-79` 与 `favorite_metadata_update.dart` 的 `info.sourceKey`）
   三处都持有 `ComicDetails`，因此 source key 可用且不依赖显示名。

改后状态：

- `models.dart:275-281` `findAuthor() = findAuthorTag() ?? deriveSourceAuthor(sourceKey, title)`；
  `models.dart:285-293` `findAuthorTag()` 保留原标签扫描逻辑（标签路径行为不变）。
- `actions.dart` 收藏项组装抽到顶层 `favoriteItemFromComic()`，`author: comic.findAuthor() ?? comic.subTitle ?? ''`
  （不再有 uploader 回退）。
- 详情副标题 `comic_page.dart:379` `comic.subTitle ?? comic.findAuthor()` 自动复用规则；
  阅读器/历史 `reader_entry_loader.dart:63` `comic.data.findAuthor() ?? ''` 同样自动复用。
- 上传者仍只在信息区展示：`comic_page.dart:800-804`。

## 2. 真实标题样本（task 1.2）

本机 dev 数据目录（`~/Library/Application Support/com.github.lezy233.veneranext/dev/`）的
`local_favorite.db` 与 `history.db` 均为 **0 行**（无历史/收藏可采），故改用**实际来源请求**：
2026-12-06 直连 `https://wn01.link/`（301 → `https://wnacglink.com/` 域名列表），取其中的
`https://www.wnacg.site/` 首页与 `/albums-index-page-{2,3,5}.html`，
用来源脚本 `parseComic` 的选择器（`div.info > div.title > a`）取出 96 条去重真实标题。
四类样本（同时写进 `test/features/comic_source/source_author_rules_test.dart`）：

| 类别 | 样本（真实抓取；★ 为 owner 提供的历史样本） | 期望 |
|------|------|------|
| 首括号为作者 | `[アマタニハルカ] 罰カノ2〜ムッツリ広瀬ちゃんの逆襲〜 [中国翻訳]` | `アマタニハルカ` |
| 首括号为作者 | `[上藤政樹] 精霊特捜フェアリィセイバーW 魔羅蜜教の淫謀` | `上藤政樹` |
| 首括号为作者 | `[春待氷柱 (名宵)] 神絵師と神レイヤーがオフパコする話｜… [中国翻訳] [DL版]` | `春待氷柱 (名宵)` |
| 首括号为作者 | `[云呑めお] 魅恶ちる先生の诱惑 [中国翻译] [无修正] [DL版]` ★ | `云呑めお` |
| 首括号为作者 | `[志乃武丹英] 女装義兄の女体化計画 [BLUE氪个人翻译] [DL版]` | `志乃武丹英` |
| 首括号为作者 | `[Machi]白兔` | `Machi` |
| 首括号为作者 | `[リボシカ] フェルンたちは少し怪しい村に来てしまい…。(葬送のフリーレン) [中国翻译]` | `リボシカ` |
| 首括号为元数据 | `[無修正] 逆流茶会百合CG大合集` ★ | `null` |
| 首括号为元数据 | `[有碼] NEKOPARA After`（按真实 `[遊戲CG][NEKOPARA After][有碼]` 构成的同类反例） | `null` |
| 无括号 | `亜人ハーレム` ★ / `WEEKLY快楽天 2026 No.45` / `G-エッヂ Vol.081` | `null` |
| 无括号（非开头括号） | `Arty Huang (Arty亞緹) - 鏈鋸人 瑪奇瑪` | `null` |
| 多括号前缀 | `[ほたる][オリジナル]引きこもり陰キャ女子、ちんぽでスクールカースト下剋上` | `ほたる` |
| 多括号前缀 | `[べろせ][夜のがっこう鬼ごっこ！！]` ★ | `べろせ` |

另外覆盖：全角 `［云呑めお］`、方头括号 `【Chizuru】…`、句中/句尾括号不参与、
空括号/纯数字/超长（>40）/括号未闭合、翻译与版本元数据（`中国翻译`/`無修正`/`DL版`/`全彩`/`汉化`/`オリジナル`/`某某汉化组`）。

## 3. 改动文件

新增：

- `lib/features/comic_source/source_author_rules.dart`
  —— `AuthorFromTitle`、`sourceAuthorRules`（仅 `wnacg`）、`deriveSourceAuthor()`、`authorFromWnacgTitle()`
  与私有解析/黑名单/校验；纯函数，无 IO、无网络、无可变全局状态。
- `test/features/comic_source/source_author_rules_test.dart`（25 例）
- `test/features/comic_details/favorite_item_author_test.dart`（6 例）
- `test/features/favorites/favorite_metadata_author_test.dart`（7 例）

修改：

- `lib/features/comic_source/models.dart`：`findAuthor()` 改为「标签 > 注册来源标题规则 > null」，
  新增公开 `findAuthorTag()`（来源声明值；供批量路径使用）。
- `lib/features/comic_details/actions.dart`：删除 `comic.uploader` 作者回退；组装逻辑抽为
  顶层 `favoriteItemFromComic()` 以便回归锁定。
- `lib/features/favorites/favorite_metadata_update.dart`：新增 `_author()` 纠正分支（见 §5）。
- `lib/features/follow_updates/follow_updates_manager.dart`：作者取值改为 `findAuthorTag()`
  （仅来源声明值，见 §5）。
- `test/features/follow_updates/follow_updates_test.dart`：新增「文件夹级检查不从标题推导作者」用例（+1）。

未改动：`proposal.md` / `design.md` / `specs/` / `openspec/specs/` / `pubspec.yaml` / `pubspec.lock` /
`assets/init.js` / 已安装来源脚本。

## 4. 命令与计数

环境：`fvm` 3.47.7 安装目录为空（`fvm flutter` 报 `3.47.7 is not installed`，离线安装失败），
故使用 homebrew Flutter **3.47.7**（`flutter --version` 与 `.fvmrc` 一致）执行下述命令；
本机 7897 代理未监听，网络直连可用。

```
flutter analyze --fatal-infos --fatal-warnings
# → No issues found! (ran in 18.2s)   —— 0 项
flutter analyze ... lib/features/comic_source lib/features/comic_details/actions.dart \
  lib/features/favorites/favorite_metadata_update.dart lib/features/follow_updates \
  test/features/comic_source/source_author_rules_test.dart ...   # 只看本 change 触达面
# → No issues found! (ran in 12.0s)   —— 0 项

flutter test test/features/comic_source/source_author_rules_test.dart
# → All tests passed! (25)
flutter test test/features/comic_details/favorite_item_author_test.dart
# → All tests passed! (6)
flutter test test/features/favorites/favorite_metadata_author_test.dart \
             test/features/follow_updates/follow_updates_test.dart
# → All tests passed! (11，其中本 change 新增 7 + 1)

# 保护回归（作者 / 收藏元数据 / 来源解析相关既有测试）
flutter test test/features/favorites/favorite_metadata_update_test.dart \
             test/features/favorites/favorite_models_test.dart \
             test/features/favorites/creator_platform_names_test.dart \
             test/features/favorites/author_shelf_model_test.dart \
             test/features/favorites/favorite_filters_test.dart \
             test/features/comic_source/source_parser_test.dart \
             test/features/comic_source/chapter_position_test.dart
# → All tests passed! (52)，0 skip

flutter test test/features/follow_updates \
             test/features/comic_details/favorite_lifecycle_test.dart \
             test/features/comic_details/comic_details_page_test.dart \
             test/features/comic_details/action_button_test.dart
# → All tests passed! (61)，0 skip

git diff --check      → 干净
git status pubspec.lock assets/init.js pubspec.yaml → 零差异
```

既有失败（**本 change 无关，环境基线**）：对整个目录跑 `test/features/favorites test/features/comic_source`
时 6 例 `flutter_qjs` 原生库加载失败（`Failed to load dynamic library 'flutter_qjs.framework/flutter_qjs'`，
路径落在 `darwin-x64` engine 目录），涉及 `favorite_metadata_source_test`(3)、
`source_update_ownership_test`(1)、`source_setting_callback_ownership_test`(1)、
`source_editor_ownership_test`(1)，均为 qjs 原生依赖不可用，与作者解析无关；其中一条会让进程挂住，
故保护回归改为按「作者/收藏元数据/来源解析」精确选文件执行（上表 52 + 61 全绿、0 skip）。

## 5. 纠正边界与局限

纠正边界（`favorite_metadata_update.dart` `_author()`），四条同时成立才替换旧作者：

1. `findAuthor()`（标签或标题规则）给出非空作者；
2. 本次来源返回的 `uploader` 非空；
3. 旧 `item.author` 与 `uploader` **完全相同**（可证伪的旧错值）；
4. `ComicType.fromKey(info.sourceKey) == item.type`（来源 key 未变）。

其它情况一律保留 `item.author`：用户手改过的作者不会被覆盖，标题不可解析时保持原值；
替换复用本次已读的 `info`，不触发额外请求，且幂等（第二次刷新时 `author != uploader` 直接保留）。

为何不在 `follow_updates_manager` 做同样替换：该路径从来没有 uploader 回退（改前
`info.findAuthor() ?? info.subTitle ?? tags['author'] ?? comic.author`，对 `wnacg` 只会保留原值），
没有错值可纠；而且「检查更新」是文件夹级批量动作，会对成百上千条收藏一次性写回，
属于本 change spec「MUST NOT 发起批量重写」的禁区。为避免 `findAuthor()` 单入口后它变成批量
标题重写路径，这里固定取 `findAuthorTag()`（仅来源声明值），把标题规则留在用户单条触发的元数据刷新。
这与 design §2「更新检查复用 findAuthor」的字面表述有差异，请 architect 复核。

已知残留（**需裁定，未擅自改规则**）：真实标题 `[遊戲CG][NEKOPARA After][有碼]` 按 design §2
「取第一个不在黑名单的括号组」会得到作者 `NEKOPARA After`（`遊戲CG` 命中 `cg` 被跳过，第二组是作品名而非作者）。
这与 spec「无法可靠判断时 MUST 返回空」冲突。可选修法：① 首组为元数据时直接返回 `null`；
② 追加黑名单/作品名特征。本 change 按 design 字面实现，未在代码中偏离契约，等 architect 裁定。

其它保守取舍（都是「宁可空，不误判」）：

- 标题以圆括号开头（如 `(C108) [サークル (作者)] …`）不解析，作者留空；design 只约定 `[X]`/`［X］`。
- 方头括号 `【X】` 额外支持（`【Chizuru】…` → `Chizuru`），`遊戲CG` 等元数据由 `cg` 关键词拦截。
- 黑名单是有限集合：新误判按 design 指引追加黑名单条目 + 表驱动回归修复。
- 真实来源抓取需要联网（本次靠直连完成），5.x 的实机验收（详情副标题、收藏创作者区、上传者仍在信息区、
  已有错误作者自愈）仍需 owner 在本机 GUI 上完成，本 change 不做提交。
