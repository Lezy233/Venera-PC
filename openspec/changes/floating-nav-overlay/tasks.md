# Tasks

> 分支：`ui/desktop-defaults-refactor`（不 merge/push）。每卡完成后提交一个 commit 并勾选对应任务。

## 1. 头部导航控件与 macOS 对齐

- [ ] 1.1 tokens 增加 `AppSizes.navControlWidth = 40`、`floatingNavWidth = 128`、`floatingNavLeadingInset = 136`；`DesktopWorkspaceNavControls` 三按钮统一 40×36 命中区与 18px 图标，保持 tooltip/禁用态/键盘行为；补 widget 几何测试。
- [ ] 1.2 macOS 红绿灯与侧栏头部控件同一垂直中心：扩展 macOS Runner MethodChannel 与 `DesktopSidebarHeader` 调用，侧栏展开/预览/隐藏时同步可见性与位置；Dart 侧以 mock 测试通道调用与几何；注明 macOS 实机复验待 owner。

## 2. 胶囊 overlay 与页面头部避让

- [ ] 2.1 移除 `BookshelfWorkspace` 的 52px 顶部整体留白；胶囊固定在内容区左上 overlay，尺寸由 token 推导。
- [ ] 2.2 `Appbar`/`SliverAppbar`（含搜索栏）在胶囊存在时 leading 侧避让 `floatingNavLeadingInset`，页面标题/右 actions 与胶囊同一行；原需要 leading 按钮的页面先避让再排按钮。
- [ ] 2.3 页面头部空白带与胶囊空白区域可拖窗（`DragToMoveArea` 置于背景层），按钮与可点控件不被吞；更新 `details_wide_layout_test`、`workspace_floating_nav_test`、`shell_page_back_test` 等断言。

## 3. 阅读器共行与返回去重

- [ ] 3.1 `ReaderTopBar` 在 `shellProvidesPageBack` 时隐藏自身 BackButton 并在 leading 侧避让胶囊；壳层返回触发与 `reader.onExit` 等价的退出（保存/退出守卫），沉浸阅读不显示胶囊、保留自身返回；补/改阅读器返回与折叠胶囊共行测试。

## 4. 验证

- [ ] 4.1 `fvm flutter analyze --no-pub --fatal-infos --fatal-warnings` 0；`fvm dart format` 改动文件；全量 `tool/test.sh` 0 失败；本 change 归档前核对全部任务勾选。
