# Proposal

## Why

owner 反馈「绅士漫画」（`wnacg` 源）把**上传者**当成了作者：收藏里显示的创作者、详情标题下副标题、阅读器历史里记录的 author 都变成了上传者昵称。核对代码与已安装来源脚本后，链路是明确的：

- `wnacg.js` 的 `loadInfo` 只返回 `tags`（`章節/頁數`、`分類`、`標籤`）与 `uploader`，**没有作者信息**；
- `lib/features/comic_details/actions.dart` 的 `_toFavoriteItem()` 用 `comic.findAuthor() ?? comic.subTitle ?? comic.uploader ?? ''` 组装收藏项，于是 `uploader` 被写成 `author`；
- 收藏创作者分栏、作者搜索与后续元数据刷新都按这个错误的 `author` 工作。

owner 同时给出可执行线索：该源漫画名称格式统一，作者可从漫画名提取。因此本次既要把「上传者 ≠ 作者」这条契约钉死，也要为**该源**提供一条保守、可测试的标题前缀提取规则。

## What Changes

- 作者 MUST NOT 再由 `uploader` 回退得到；`uploader` 只能作为独立的「上传者」字段展示。清除 `_toFavoriteItem()` 的 uploader 回退。
- 新增按来源注册的「标题 → 作者」提取规则（首个注册来源：`wnacg` / 绅士漫画）：只在缺少作者标签时启用，规则带黑名单（`無修正`、`中国翻译`、`DL版` 等元数据括号不得被当作作者），匹配不到就留空，不猜测。
- `ComicDetails.findAuthor()` 成为唯一入口：作者标签 > 标题规则 > 空，收藏、详情副标题、阅读器 author、更新检查全部复用。
- 既有收藏的纠偏：仅当现存 `author` 恰好等于该来源本次返回的 `uploader`、且标题规则能给出作者时，刷新元数据才替换；真实作者与普通用户不改写。
- 新增回归：标题规则表驱动单元测试（含黑名单与反例）、收藏项 author 断言、更新检查不把 uploader 写回 author、未注册来源零变化。

## Capabilities

### New Capabilities

- `comics/source-author-attribution`: 规定来源作者归属：作者与上传者分离、按来源注册的标题提取规则、既有错误数据的纠正边界。

### Modified Capabilities

无。`favorites/author-manual-order` 与 `search/profiles-author` 的排序、平台名称、来源搜索语义不变，本次只修正进入这些能力的作者值。

## Impact

- 影响 `lib/features/comic_source/models.dart`（`findAuthor`）、新增作者规则模块、`lib/features/comic_details/actions.dart`、`lib/features/favorites/favorite_metadata_update.dart`（必要时）。
- 测试影响：`test/features/comic_source/`、`test/features/favorites/`、`test/features/comic_details/` 相关文件。
- 不新增用户可见文案（作者来自标题数据；如实现中确需文案，必须走 `.tl` 并补 zh_CN/zh_TW）。
- 不改 `pubspec.yaml`/`pubspec.lock`；不改来源脚本安装格式与 JS API（`assets/init.js`）。

## Out of Scope

- 不修改已安装的用户来源脚本（`wnacg.js` 属用户数据，不在本仓库），也不新增「编辑来源脚本」能力。
- 不为其它来源开启标题提取；新来源必须显式注册规则并附样本与测试。
- 不做全库批量重写历史收藏作者的一次性迁移工具（纠正只发生在用户触发的元数据刷新路径）。
- 不改收藏作者栏排序、平台名称树与作者搜索的既有行为。
