# Tasks

> 分支：`ui/desktop-defaults-refactor`（不 merge/push）。每卡完成后提交一个 commit 并勾选对应任务。

## 1. 头部导航控件与 macOS 对齐

- [x] 1.1 tokens 增加 `AppSizes.navControlWidth = 40`、`floatingNavWidth = 128`、`floatingNavLeadingInset = 136`；`DesktopWorkspaceNavControls` 三按钮统一 40×36 命中区与 18px 图标，保持 tooltip/禁用态/键盘行为；补 widget 几何测试。— 备注：`tokens.dart` §4/§7.1 登记三 token；`_navControlStyle`（`fixedSize` 40×36、`tapTargetSize.shrinkWrap`、18 图标）供侧栏开关与前进/后退共用，胶囊宽度由 `floatingNavWidth` 定宽；几何/禁用/键盘/回调用例见 `test/app_shell/desktop_top_bar_test.dart` 与 `test/app_shell/workspace_floating_nav_test.dart`。
- [x] 1.2 macOS 红绿灯与侧栏头部控件同一垂直中心：扩展 macOS Runner MethodChannel 与 `DesktopSidebarHeader` 调用，侧栏展开/预览/隐藏时同步可见性与位置；Dart 侧以 mock 测试通道调用与几何；注明 macOS 实机复验待 owner。— 备注：`DesktopTrafficLights.align/alignMethod=setTrafficLightsVerticalCenter` + `AppDelegate` `alignTrafficLights`（原生按 `contentView` 顶距换算移动 standardWindowButton，记默认位、随 `didResize` 复贴）；`DesktopSidebarHeader` 挂载请求 `sm + titleBarHeight/2 = 26`、卸载还原，mock 通道断言见 `test/components/desktop_traffic_lights_test.dart`、`test/app_shell/desktop_top_bar_test.dart`、`test/app_shell/workspace_side_platform_header_test.dart`；**macOS 红绿灯对齐实机效果待 owner 实机复验**。

## 2. 胶囊 overlay 与页面头部避让

- [x] 2.1 移除 `BookshelfWorkspace` 的 52px 顶部整体留白；胶囊固定在内容区左上 overlay，尺寸由 token 推导。— 备注：`AnimatedPadding(top: contentInset)` 与 `DesktopFloatingNavCluster.contentInset` 一并删除，内容区保持满高；胶囊仍为 `Positioned(left/top: AppSpacing.sm)`，宽 `AppSizes.floatingNavWidth`（128）、高 `floatingNavHeight`（36），`_showFloatingNav` 条件（侧标签栏折叠 + 无预览 + 非沉浸 + reveal==0）不变；内容改由 `FloatingNavScope` 发布胶囊可见性。
- [x] 2.2 `Appbar`/`SliverAppbar`（含搜索栏）在胶囊存在时 leading 侧避让 `floatingNavLeadingInset`，页面标题/右 actions 与胶囊同一行；原需要 leading 按钮的页面先避让再排按钮。— 备注：新增 `lib/components/floating_nav_scope.dart`（`FloatingNavScope` 继承组件 + `FloatingNavLeadingYield`）；四个头部统一走 `_headerBand`，胶囊可见时 leading 让出 136、不可见为 0，标题/页面自有 leading（如收藏页文件夹按钮）/actions 都排在避让之后且同一水平行；避让宽度按行最小内容宽度收敛，窄面板（如 292 宽收藏文件夹栏）不会被胶囊挤溢出；页面自身返回键去重仍只依赖 `shellProvidesPageBack`，未改。
- [x] 2.3 页面头部空白带与胶囊空白区域可拖窗（`DragToMoveArea` 置于背景层），按钮与可点控件不被吞；更新 `details_wide_layout_test`、`workspace_floating_nav_test`、`shell_page_back_test` 等断言。— 备注：头部与胶囊均为 `Stack` 背景层 `DragToMoveArea` + 前景交互行（前景先命中，按钮/可点标题/输入控件不被吞）；标题槽改 `Align` shrink-wrap 使标题右侧空白带可拖窗；测试断言改为 overlay 几何（内容 top=0）、避让 136/0、拖窗层与控件优先命中，见 `test/app_shell/workspace_floating_nav_test.dart`、`test/components/shell_page_back_test.dart`、`test/features/comic_details/details_wide_layout_test.dart`。

## 3. 阅读器共行与返回去重

- [x] 3.1 `ReaderTopBar` 在 `shellProvidesPageBack` 时隐藏自身 BackButton 并在 leading 侧避让胶囊；壳层返回触发与 `reader.onExit` 等价的退出（保存/退出守卫），沉浸阅读不显示胶囊、保留自身返回；补/改阅读器返回与折叠胶囊共行测试。— 备注：`ReaderTopBar` 在 `shellProvidesPageBack(context)` 且壳层非沉浸（`DesktopChromeScope.readerActions?.immersive != true`）时不渲染自身 `BackButton`，顶部行包 `FloatingNavLeadingYield`（`FloatingNavScope.headerInsetKey`）仅在胶囊可见时让出 136，标题/右侧工具照旧；无胶囊/非壳层仍为 0 且保留自身返回，沉浸（壳层隐藏胶囊与顶栏）保留自身返回。壳层返回等价性核对：`DesktopWorkspace.back()` 走 `tab.navigator.maybePop()`，route `popDisposition == doNotPop` 触发 `ReaderExitGuard` 的 `PopScope.onPopInvokedWithResult(false)` → `requestExit()`，与 `ReaderTopBar.onBack → widget.onExit() → reader.requestExit()` 同一守卫路径，无需改壳层 pop 守卫。测试：`test/features/reader/reader_top_bar_test.dart` 6 例（壳层去重、胶囊 136 避让与共行、无胶囊 0、壳层外保留可点、tracked 去重、沉浸保留返回）；`test/app_shell/workspace_floating_nav_test.dart` 增折叠胶囊下「只剩胶囊返回键 + 顶栏共行标题避让 136 + 展开归零」与「沉浸隐藏胶囊、阅读器保留自身返回」；`test/features/reader/reader_exit_integration_test.dart` 增壳层胶囊返回集成例（保存中显示 `Saving...`、二次返回复用同一 attempt、历史仅写一次 page=2、无重复路由）。

## 4. 验证

- [ ] 4.1 `fvm flutter analyze --no-pub --fatal-infos --fatal-warnings` 0；`fvm dart format` 改动文件；全量 `tool/test.sh` 0 失败；本 change 归档前核对全部任务勾选。
