# Design

## Context

- `FavoriteFolderComics`（`lib/features/favorites/author_shelf.dart`）在 `shelves: true`（仅具体文件夹且 `sortMode == 'authorManual'`，全部文件夹排除）渲染 `SliverList` of `_AuthorShelf`。`_AuthorShelf` 现有大量状态：`AuthorShelfState {collapsed, normal, expanded}`、横向 `SingleChildScrollView`、`_ShelfSizeTransition`、`_ShelfDrag` 长按拖动/拖到其他 shelf、`authorShelfOrders` 持久化、`CreatorPlatformNamesView` 展开面板、`_selectionHandle` 等；`author_shelf_model.dart` 用 `authorShelves()` 按成员/别名分组并用 `orders` 排序。
- 作者过滤：`LocalFavoritesPage` 的 `authorFilters`（`Set<String>`）与 `_availableAuthors()`、`_FilterSelectRow`/`CreatorPlatformNamesView`，目前筛选只影响 `comics` 列表；`_sortModes` 在全部文件夹时排除 `authorManual`。
- 跨收藏夹：`getAllComics(folders)` 在 `localAllFolderLabel`（`^_^[%local_all%]^_^`）视图使用；数据库 `allComics(folders)` 可返回带 `folder` 的 `FavoriteItemWithFolderInfo`，但当前 LocalFavoritesPage 的 `isAllFolder` 路径按需读成员。需要确认/补齐「按收藏夹分组」所需的成员归属数据（同一漫画可在多个文件夹出现）。
- 设计契约 v0.7 §7.5 已更新作者视图规则。

## Decisions

### D1. 纵向分组视图

- `shelves: true` 改为普通 `SliverList`/分组 sliver：对每个 `AuthorShelfGroup`（`authorShelves(...)` 输出）渲染一个作者头行 + 常规卡片网格（复用 `SliverGridComics` 或等效 grid delegate：沿用 `comicFavoriteDisplayState` 的封面/列表与列数设置）。
- 作者头：作者名（`Unnamed author` 兜底）+ 数量；单行、使用设计 token 与超椭圆圆角（不抢视觉）；不显示平台别名展开、不做折叠/展开三态。可保留轻量点击动作「按此作者筛选」（可选，若实现需与筛选状态同步；不强制）。
- 删除横向滚动、`AuthorShelfState` 三态、`Shift` 滚轮、`_ShelfSizeTransition`、栏内拖动/跨栏拖动（`_ShelfDrag`、drop target、`moveAuthorFavorite` 交互）、`_selectionHandle`？——多选/hover 保留：卡片仍支持现有多选、选择、菜单、悬停反馈（hover 由卡片通用逻辑提供），跨栏去重语义沿用 `authorShelves` 的多作者成员分组（同一漫画可出现在多个作者组）。
- 不再读写/依赖 `authorShelfStates`、`authorShelfOrders` UI；`author_shelf_model.dart` 中纯粹分组/别名函数保留（`authorShelves` 的 orders 参数可留可不用），未用的持久化/移动 API 可暂留以避免破坏数据库兼容（不删除表/迁移）；如删除无引用代码需确保 analyze/test 全绿。
- 外部卡片拖动（从搜索结果拖漫画到收藏页、拖漫画到标签栏新建等）在该模式下必须恢复：作者分组不得注册抢占 `WorkspaceComicDrag`/横向手势的手势识别器；卡片只保留普通点击/长按多选/右键菜单语义。
- 平台名称查看：移出作者头；`CreatorPlatformNamesView` 仍用于右侧创作者筛选区与筛选弹窗（当前 `_platformNames(...)` 传入处），行为/搜索语义不改。

### D2. 全部文件夹 + 作者筛选/按收藏夹分组

- 「全部」文件夹继续不提供 `authorManual` 排序（`_sortModes` 排除）；但创作者筛选（`authorFilters`）在全部文件夹 MUST 可用（`_availableAuthors()` 基于全部成员，别名/规范名匹配不变）。
- 当 `isAllFolder && authorFilters.isNotEmpty`（且非搜索/非多选？保持多选可用）时，结果分区按收藏夹分组：需要带 folder 归属的成员列表（可用 `manager` 提供 `allComicsWithFolders` 或按各 `folderNames` 读取 `getFolderComics` 逐文件夹过滤作者；同一漫画多文件夹则在多组出现）；每组头显示文件夹名 + 本组数量，组内用普通卡片网格（沿用显示模式/列数）。
- 点击组头/进入某文件夹：导航到该文件夹并保留 `authorFilters`（现有 setFolder 行为保留 filters；确认 restore/偏好按需）；清除作者筛选后恢复普通的全部收藏视图。
- 兼容筛选栏/弹窗中的作者列表与平台名称视图；不改变作者别名管理、标签筛选、搜索、普通排序模式。

## Risks / Trade-offs

- `author_shelf.dart` 现约 800+ 行且被大量测试覆盖（`test/features/favorites/author_shelf_*`、`test/app_shell/workspace_author_handle_test.dart` 等）；重写会删改旧 F10 交互测试，必须按新 `author-views` 规格更新且保留业务保护（多选、别名、显示设置、键盘/访问、加载/空态）。
- 全部文件夹可能同一漫画存在多个文件夹 → 分组列表需要 `FavoriteItemWithFolderInfo` 或等价映射；若按文件夹读取成员，注意性能与 `manager` 异步/监听刷新。
- 空作者组、未命名作者、大小写/别名合并、多作者作品重复展示语义需要测试覆盖。
