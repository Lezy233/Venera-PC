# Proposal

## Why

聚合搜索会把方案内多个来源的结果纵向堆在一起。来源一多，想看的来源被挤到几屏之外，而每个来源区段标题目前只能整体点击进入单源结果页，既不能收起，也不能只保留标题。owner 要求「聚合搜索时可折叠某个搜索源」，以便在同一页里快速跳过不关心的来源。

现状：`lib/features/search/aggregated_search_page.dart` 的 `_SliverSearchResult` 把整段（标题 + 结果/加载/错误）包在一个 `ClickInkWell` 里，点击任意位置都会跳转到单源 `SearchResultPage`；没有折叠状态，也不保存任何区段可见性。

## What Changes

- 每个来源区段标题右侧新增折叠/展开控件（Material `expand_more` / `chevron_right`，tooltip 复用既有 `Collapse` / `Expand` 词条），默认展开。
- 折叠 SHALL 只隐藏结果区，不销毁已加载数据、不重新请求、不改变分页游标；再次展开恢复同一批结果与滚动位置。
- 折叠态标题 SHALL 显示来源名与状态摘要（加载中 / 失败 / 无结果 / 结果条数），不允许折叠后只剩空白。
- 「点击标题进入该来源的单源结果页」保留，但与折叠控件分离：折叠按钮的点击 MUST NOT 触发跳转。
- 折叠状态纳入该页既有的工作区现场捕获（`captureWorkspaceView` / `restoreWorkspaceView`），切换标签返回或重启恢复时与关键词、来源列表、滚动一致；不新增独立设置项。
- 折叠控件 MUST 可键盘操作（焦点可见、Enter/Space 切换），并有可读语义标签。

## Capabilities

### New Capabilities

- `search/aggregate-source-collapse`: 规定聚合搜索页按来源折叠/展开的行为、数据保留、状态摘要、可访问性与现场恢复。

### Modified Capabilities

无。`search/profiles-author` 的来源顺序、选项解析、单源分页与方案语义不变。

## Impact

- 影响 `lib/features/search/aggregated_search_page.dart`（区段结构与 `captureWorkspaceView`/`restoreWorkspaceView` 的字段）。
- 可能影响 `test/app_shell/workspace_aggregate_state_test.dart` 与 `test/features/search/` 下的聚合/方案测试（新增字段的必要兼容）。
- 文案：复用 `Collapse`、`Expand`、`Loading`、`No search results found`、`Search source unavailable: @source`（zh_CN/zh_TW 均已存在）；若实现引入新文案，必须同时补 zh_CN/zh_TW。
- 不改 `pubspec.yaml`/`pubspec.lock`，不改搜索来源 API 与方案存储格式。

## Out of Scope

- 不做「全部折叠/全部展开」批量控件、不做拖拽改变来源顺序（顺序由搜索方案决定）。
- 不记忆为全局偏好（不写 `settings`），折叠状态只随标签现场存在。
- 不改聚合搜索的并发加载策略、失败重试机制与单源结果页行为。
