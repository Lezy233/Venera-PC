# Tasks

> 分支：`ui/desktop-defaults-refactor`（不 merge/push）。每卡完成后提交一个 commit 并勾选对应任务。

## 1. 排序方式持久化修复

- [x] 1.1 复现「单文件夹改排序→切其他文件夹→切回仍显示/生效手动」：补回归测试（改排序、切换文件夹、重新进入/重启保持所选方式），定位 `_setSortMode`/`_storedSortMode`/`didUpdateWidget`/持久化链路根因并修复；保护保存失败回退与既有手动排序行为。
  - 备注：排序写盘链路本身无丢失（SQLite `favorite_order_scopes` + 旧 `local_favorites_sort_modes` 均正确）。根因是 `LocalFavoritesPage` 把 `sort` 放进 `WorkspaceViewState` 的页面级视图快照（`captureWorkspaceView`/`restoreWorkspaceView`，key 为 `local-favorites`，按页面而非按文件夹）；`WorkspacePageBinding._captures` 又以视图 key 共享，切文件夹重建页面后旧页面 `detach` 会取走新页面的 capture，快照从此停在旧值，切回时 `restoreWorkspaceView` 用旧快照（「手动」）覆盖 `_storedSortMode()` 读回的正确值，同时另一个文件夹也会继承上一文件夹的排序。修复：排序不再进入页面级视图快照（捕获移除 `sort`，恢复忽略旧的 `sort` 字段），一律由 `_storedSortMode()` 按文件夹读取；`_setSortMode` 失败提示与回退、旧隐式字段读取保持不变。回归测试 `test/features/favorites/favorites_sort_persistence_test.dart`（切换/重建+重启旧快照/旧字段兼容/保存失败回退）。

## 2. 收藏页专属开关与左侧文件夹栏常驻

- [ ] 2.1 壳层（window_frame / bookshelf_workspace / 折叠胶囊）不再渲染收藏页专用左/右栏开关；收藏页页头 leading 放文件夹栏开关，actions 放「视图与筛选」开关；更新相关测试。
- [ ] 2.2 宽屏两标签栏形态：左侧文件夹栏改为页面内常驻可折叠/可调宽面板（状态持久），点击文件夹不自动收起；窄窗保留覆盖选择器（选中后可关闭）；更新 `favorites_page`/`sidebar_sections`/`vertical` 测试几何与行为断言。

## 3. 右侧栏统一与页头入口

- [ ] 3.1 右侧栏合并「显示（封面/列表、列数）+ 排序 + 筛选（阅读状态/创作者/标签）」；页头移除独立显示模式按钮及宽屏筛选弹窗入口，只留单一「视图与筛选」开关（激活指示）、Sync 与更多；窄屏 sheet/dialog 覆盖全部项；补/改测试。

## 4. 验证

- [ ] 4.1 analyze 0 项、format 干净、全量 `tool/test.sh` 0 失败；归档前核对全部任务勾选。
