# Design

## Context

- 收藏壳层开关：`FavoritesPage._syncChrome` 调 `chrome.setLeftSidebar(...)`；`LocalFavoritesPage._syncChrome` 调 `chrome.setRightSidebar(available: width > 900 && !searchMode && !multiSelectMode, expanded: _filterPanelOpen, toggle: _toggleRightCallback)`；`DesktopLayoutControls`（`desktop_top_bar.dart`）仅在 `chrome.favoritesActive == true` 时渲染在 `window_frame.dart` 顶栏或 `BookshelfWorkspace` 工具栏。侧标签栏模式下 window_frame 顶栏隐藏、`BookshelfWorkspace` 工具栏 `showToolbar=false`，折叠胶囊也只有 workspace nav controls → 两个开关找不到。
- 侧边标签栏模式：`FavoritesPage` 默认 `_sideSelectorOpen = true`，左栏为页内 `Positioned` 覆盖层；`FavoritesFolderSidebar.onSelected` 触发 `_closeSideSelector`；普通宽屏模式（非 side tab）左栏为 `AnimatedPositioned` + `leftBarCollapsed` 偏好。
- 右侧栏：`LocalFavoritesPage._buildFilterPanel` 包含 Sort / Filter reading status / 作者与标签分区；页头 actions 有 `FavoriteDisplayButton`（`FavoritePreferences.displayMode`）、Sync、`更多`（按需）以及宽屏>900 时不再显示的筛选弹窗触发（宽屏用右栏，窄屏用 sheet/dialog）。
- 排序持久化：`_setSortMode` → `AppDataOperations.instance.access` → `manager.setOrderScopeMode(scope, value)`（SQLite `favorite_order_scopes.mode`）→ `_persistSortMode(folder, value)`（`implicitData['local_favorites_sort_modes']`）。`_storedSortMode()` 优先 `manager.orderScopeMode(scope)`，再读 `implicitData` 旧字段。owner 复现：单文件夹右栏→排序改其他→切其他文件夹再切回→显示「手动」。需要先用测试复现定位（重点检查 `didUpdateWidget` 重读、`setOrderScopeMode` 的异步时机、`_sortModes` 与 `favoriteSortModes` 索引/标签映射、保存失败被吞等），不预设根因。
- 设计契约 v0.7 §7.5 已写收藏页规则。

## Decisions

### D1. 收藏页专属开关归位

- 删除壳层中 `DesktopLayoutControls` 对收藏页侧栏的渲染（`window_frame.dart`、`bookshelf_workspace.dart`），不再依赖 `chrome.favoritesActive` 显示两枚按钮。
- `FavoritesPage`/`LocalFavoritesPage` 页头 leading：文件夹栏开关（宽屏常驻时也保留，用于手动折叠/展开；窄窗为打开覆盖选择器）。actions：单一「视图与筛选」开关（图标如 `tune`/`filter_list`；当存在非默认排序/筛选时显示激活色或圆点；宽屏切换右栏开合，窄窗打开筛选 sheet/dialog），保留 Sync 与「更多」。多选/搜索态沿用各自动作栏。
- 迁移后更新 `DesktopLayoutControls` 相关测试（收藏页开关不再出现在壳层顶栏/胶囊；页头内可见可点）。

### D2. 左侧文件夹栏常驻

- 统一顶部/侧边标签栏形态：宽屏收藏页使用页面内左栏（`FavoritesFolderSidebar`），可折叠/拖宽（复用现有偏好与宽度范围 `leftBarCollapsed`/`_leftBarWidth` + LayoutPreferences），侧边标签栏模式不再用覆盖 `_sideSelectorOpen` 作为宽屏主形态；窄窗（`< favoritesTwoPanelChangeWidth` 或 compact）才用覆盖选择器，选中目录后可关闭。
- 点击文件夹（`setFolder`）只更新 `folder/isNetwork`，不得调用 `_closeSideSelector`/折叠左栏；目录树保持滚动位置与展开状态。
- 侧栏模式还包含系列/网络分组导航；`FavoritesFolderSidebar` 在两种形态下保持一致行为与持久化。

### D3. 右侧栏统一（显示 + 排序 + 筛选）

- `_buildFilterPanel` 顶部增加「显示」分区（复用 `FavoritePreferences.displayMode` 的封面/列表切换与 `galleryColumns` 列数，或等价控件），随后排序、阅读状态、创作者、标签；继续用 token/设置分组样式。
- 页头移除独立 `FavoriteDisplayButton` 等散落控件，只保留「视图与筛选」开关（切右栏/窄屏 sheet/dialog）、Sync、更多；宽屏不再弹筛选对话框，窄屏 sheet/dialog 仍覆盖全部显示/排序/筛选项。
- 多选/搜索模式保持既有工具栏，不破坏批量动作。

### D4. 排序持久化修复

- 写复现 widget/单元测试：单本地文件夹改排序（如 `timeNewest`）→ 切另一文件夹 → 切回 → 仍为该排序；再模拟重建/重新进入仍保持。覆盖 `_setSortMode` 路径与右栏显示；定位失败根因后修复，并补 network/系列（如适用）与保存失败回退不假成功的既有行为保护。
- 不改动顺序数据模型与 `favorite_order_scopes` 表结构；旧 `local_favorites_sort_modes` 兼容读取保留。

## Risks / Trade-offs

- `DesktopLayoutControls` 仍可能服务于其他收藏布局；确认无其他用途后再移除或保留兼容导出。
- 左栏从覆盖改常驻会改变 `favorites_page_test`/`sidebar_sections_test`/`workspace_vertical_sidebar_test` 等几何断言；必须更新而非放宽。
- 窄窗行为必须保持（覆盖选择器仍能开关）；不要把窄窗也强行常驻。
- 排序 bug 根因未定，卡内先写红灯测试再修；修复须通过全量回归。
