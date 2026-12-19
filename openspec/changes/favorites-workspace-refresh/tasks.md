# Tasks

> 分支：`ui/desktop-defaults-refactor`（不 merge/push）。每卡完成后提交一个 commit 并勾选对应任务。

## 1. 排序方式持久化修复

- [x] 1.1 复现「单文件夹改排序→切其他文件夹→切回仍显示/生效手动」：补回归测试（改排序、切换文件夹、重新进入/重启保持所选方式），定位 `_setSortMode`/`_storedSortMode`/`didUpdateWidget`/持久化链路根因并修复；保护保存失败回退与既有手动排序行为。
  - 备注：排序写盘链路本身无丢失（SQLite `favorite_order_scopes` + 旧 `local_favorites_sort_modes` 均正确）。根因是 `LocalFavoritesPage` 把 `sort` 放进 `WorkspaceViewState` 的页面级视图快照（`captureWorkspaceView`/`restoreWorkspaceView`，key 为 `local-favorites`，按页面而非按文件夹）；`WorkspacePageBinding._captures` 又以视图 key 共享，切文件夹重建页面后旧页面 `detach` 会取走新页面的 capture，快照从此停在旧值，切回时 `restoreWorkspaceView` 用旧快照（「手动」）覆盖 `_storedSortMode()` 读回的正确值，同时另一个文件夹也会继承上一文件夹的排序。修复：排序不再进入页面级视图快照（捕获移除 `sort`，恢复忽略旧的 `sort` 字段），一律由 `_storedSortMode()` 按文件夹读取；`_setSortMode` 失败提示与回退、旧隐式字段读取保持不变。回归测试 `test/features/favorites/favorites_sort_persistence_test.dart`（切换/重建+重启旧快照/旧字段兼容/保存失败回退）。

## 2. 收藏页专属开关与左侧文件夹栏常驻

- [x] 2.1 壳层（window_frame / bookshelf_workspace / 折叠胶囊）不再渲染收藏页专用左/右栏开关；收藏页页头 leading 放文件夹栏开关，actions 放「视图与筛选」开关；更新相关测试。
  - 备注：`DesktopLayoutControls`（两枚收藏专用左/右栏位图开关）已从 `desktop_top_bar.dart` 删除，`window_frame.dart` 顶栏与 `bookshelf_workspace.dart` 工具栏不再渲染它（折叠胶囊原本也只有 bookshelf 开关 + 历史）。确认无其他页面依赖：`chrome.setLeftSidebar/setRightSidebar` 保留，仅服务 View 菜单与 Ctrl+B / Ctrl+Shift+B 快捷键。新增 `lib/features/favorites/favorites_header_controls.dart`：`FavoritesFolderBarSwitch`（宽屏折叠/展开左栏，窄窗开覆盖选择器）与 `FavoritesViewFilterSwitch`（宽屏切右栏开合，窄窗开筛选 sheet/dialog；非默认排序或任一筛选亮 `accent`）。`FavoritesPage`（未选文件夹页，视图与筛选禁用并以既有 tooltip「当前页面无可切换的侧栏」说明）与 `LocalFavoritesPage` 头部都换成这两枚开关：`LocalFavoritesPage` 移除 `forceShowFolders`，改收 `folderBarExpanded`/`toggleFolderBar`（可选，独立页回退 `showFolders`）；窄屏原 `Filter` 按钮由「视图与筛选」开关取代（窄屏 Filter 转换操作抽成 `_openFilterDialog`）；`FavoriteDisplayButton` 仍保留待 3.1/T6:F 收口。新增文案 `View and filter`（zh_CN 视图与筛选 / zh_TW 視圖與篩選）。测试：新增 `test/features/favorites/favorites_header_controls_test.dart`（四例：宽屏两开关可点并折叠/展开左栏与右栏且持久、点击文件夹保序、窄屏选择器、激活指示）；`desktop_top_bar_test.dart` 三例 `DesktopLayoutControls` 旧测替换为「壳层导航控件只留 bookshelf 开关与历史，回调仍可用」；`workspace_vertical_sidebar_test.dart` 增「壳层不渲染收藏专用开关」（顶栏/工具栏/胶囊）；`favorites_view_persistence_test.dart` 与 `creator_platform_names_view_test.dart` 的 `Filter` tooltip 更新为 `View and filter`。
- [x] 2.2 宽屏两标签栏形态：左侧文件夹栏改为页面内常驻可折叠/可调宽面板（状态持久），点击文件夹不自动收起；窄窗保留覆盖选择器（选中后可关闭）；更新 `favorites_page`/`sidebar_sections`/`vertical` 测试几何与行为断言。
  - 备注：`FavoritesPage` 宽屏判定改为与标签栏位置无关（`width > favoritesTwoPanelChangeWidth`），side tab bar 模式不再用覆盖 `_sideSelectorOpen` 作主形态，`favorites-sidebar-tree` + `SidebarResizeHandle` 常驻；`_sideSelectorOpen` 只在窄窗 side 形态渲染（`!twoPanel && _sideTabBar && _sideSelectorOpen`），窄屏 top 形态仍走既有 modal 选择器；窄屏 top 仍保留离屏页面树（状态与几何断言不变）。`setFolder` 不折叠、不调 `_closeSideSelector`，树滚动位置保持（回归断言）。`_toggleLeftCallback` 换成 `_toggleFolderBar`（宽屏折叠、窄屏开选择器），`chrome.leftAvailable/leftExpanded` 与 `toggleRight` 状态同步保留供后续 T6:F 衔接。测试：`sidebar_sections_test.dart` 两条 side 用例改为「side 形态左栏常驻 + 键盘分组切换 + 折叠态跨位置/重启持久」；`workspace_vertical_sidebar_test.dart` / `workspace_vertical_tabs_test.dart` 相应改为宽屏常驻左栏 + 窄窗（600）覆盖选择器可关可开；侧栏预览面板/垂直标签栏不含收藏树的断言改为按容器限定。另：`workspace_tab_input_test.dart` 的长标题 hover 断言改为先把指针移出标签区再悬停——壳层去掉两枚收藏按钮后标签条变宽，停驻指针恰好落在同一标签内导致 enter 不再触发（既有断言与业务语义未变）。

## 3. 右侧栏统一与页头入口

- [x] 3.1 右侧栏合并「显示（封面/列表、列数）+ 排序 + 筛选（阅读状态/创作者/标签）」；页头移除独立显示模式按钮及宽屏筛选弹窗入口，只留单一「视图与筛选」开关（激活指示）、Sync 与更多；窄屏 sheet/dialog 覆盖全部项；补/改测试。
  - 备注：新增 `FavoriteDisplaySettings`（`lib/components/favorite_display.dart`）= 显示模式（列表/画廊）+ 画廊列数（自动/2–6，仅画廊态）两行，沿用 `FavoritePreferences.displayMode`/`galleryColumns` 的 `saveSetting` + `appdata.updateSettings` + `GlobalPreferenceStore` 保存路径与 `SettingsSaveState` 保存中/失败重试反馈，行样式复用右栏既有 `ListTile` + `Select`（超椭圆圆角）。`_buildFilterPanel` 自上而下改为 显示 → 排序 → 阅读状态 → 创作者 → 标签，拖宽/开合持久与既有筛选排序行为不变；窄屏 dialog 与移动端 sheet 共用的 `_FavoriteFilterEditor` 顶部插入同一显示分组（显示即时保存，排序/筛选仍走 Confirm/既有路径）。页头：`LocalFavoritesPage` 移除 `FavoriteDisplayButton`；`NetworkFavoritePage`（普通页与文件夹页）改用新增 `FavoritesDisplaySwitch`（`favorites_header_controls.dart`，同一「视图与筛选」开关，打开只含显示分组的 dialog/sheet，显示非默认时亮 `accent`）；未选文件夹页保持禁用开关；多选/搜索动作栏未动。`FavoriteDisplayButton` 保留给搜索结果页与聚合搜索页（回归通过）。新增文案 `Columns`（zh_CN 列 / zh_TW 欄）。测试：新增 `test/features/favorites/favorites_view_settings_test.dart` 8 例（宽屏右栏五组顺序且显示/列数/排序/筛选生效并落盘、窄屏 dialog 同组项可改、移动端 bottom sheet 同组项即时生效、宽屏无独立显示按钮且不开筛选弹窗 + 右栏可拖宽/开合持久、激活指示仅随非默认排序/筛选、未选文件夹页边界、网络收藏两处页头单一开关）；`test/features/favorites` 703 通过、`test/app_shell` 205 通过、`test/components` 381 通过、搜索/设置显示按钮回归 13 通过；analyze 0 项。备注：桌面宿主窄窗默认走 dialog，移动端 sheet 分支由新增 `@visibleForTesting` 的 `showFilterSheetForTesting` 在测试中直接驱动。

## 4. 验证

- [x] 4.1 analyze 0 项、format 干净、全量 `tool/test.sh` 0 失败；归档前核对全部任务勾选。备注（2026-12-20）：全量 6113 通过 / 150 跳过 / 0 失败；排序回归 4 例绿、右栏/页头测试绿。
