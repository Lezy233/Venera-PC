# Design

## Context

- 现状：`BookshelfWorkspace` 在 `sideTabBar`（macOS/Linux 侧边标签栏）折叠、无预览、非沉浸时显示 `DesktopFloatingNavCluster`，并用 `AnimatedPadding(top: 52)` 给整个 `widget.child` 让位；`DesktopFloatingNavCluster.contentInset = floatingNavHeight + 2×sm`。
- 页面头部：`Appbar`/`SliverAppbar` 在 `shellProvidesPageBack(context)` 时不渲染自身返回键；`SliverSearchBar`/`AppSearchBar` 已适配。阅读器 `ReaderTopBar`（`lib/features/reader/top_bar.dart`）仍固定显示 `BackButton` + `onExit`。
- 侧栏头部：`DesktopSidebarHeader`（`desktop_top_bar.dart`）位于悬浮面板内（顶部内嵌 8px），macOS 红绿灯由原生 `NSWindow` 定位，不随面板下移；`DesktopBookshelfToggle` 图标 18，前进/后退 IconButton 默认 24。
- 设计契约 v0.7 §4/§7.1 已更新为 overlay + `floatingNavLeadingInset` + 头部避让 + 拖窗 + 红绿灯对齐。

## Decisions

### D1. 胶囊 overlay，与页面头部同一行

- 移除 `BookshelfWorkspace` 全局 `AnimatedPadding(top: 52)`（以及 `floatingNavHeight + 2sm` 顶部预留的语义）。
- 胶囊 `Positioned(left: sm, top: sm)` 固定 overlay，尺寸稳定：宽 `AppSizes.floatingNavWidth`（128 = 3×40 + 2×xs）、高 `floatingNavHeight`（36）。`DesktopWorkspaceNavControls` 三按钮改为统一 `navControlWidth`×36 命中区与 18px 图标。
- 页面头部避让：`Appbar`/`SliverAppbar` 在 `shellProvidesPageBack`（含胶囊存在）时在 leading 侧插入 `floatingNavLeadingInset`（136）的空白槽，title 与 actions 从胶囊右侧开始；页面头部原本需要 leading 按钮（如收藏页文件夹按钮）时，先排胶囊避让再排自身按钮。用共享 helper（如 `workspaceHeaderLeadingInset(context)`）统一判断，避免各页硬编码。
- 胶囊只在侧栏折叠且无预览且非沉浸时存在；展开/预览后壳层导航按钮回到侧栏头部，头部避让归 0。

### D2. 顶栏可拖窗

- 页面头部（Appbar/SliverAppbar 与阅读器顶栏）背景层加入 `DragToMoveArea`，覆盖其空白区域；按钮/InkWell/文本选择等交互控件在命中测试中优先，不因背景拖拽失效。
- 胶囊本身非按钮的 padding/空白同样可拖窗；胶囊不在时不影响原窗口拖动区域（macOS 标题栏/原生拖动行为保持）。

### D3. 阅读器与壳层返回去重

- `ReaderTopBar` 在 `shellProvidesPageBack(context)` 时隐藏自己的 BackButton，并在 leading 侧让出 `floatingNavLeadingInset`；标题与右侧工具保持原行为。
- 壳层返回（顶栏/侧栏头部/胶囊 back）必须触发与 `ReaderTopBar.onBack`（`reader.onExit`）等价的退出路径（保存/退出守卫/路由与现场清理）。实现优先让壳层 return 通过既有 `WorkspacePageScope`/reader actions 调用 `requestExit`；若不可行，在 `ReaderTopBar` 隐藏自身返回前确保 `Navigator` pop 被 `exit_guard` 接管（已有请求退出守卫），并用 `reader_exit_integration` 场景验证「边栏收起 + 壳层返回 = 一次退出与保存」。
- 沉浸阅读不显示胶囊，`ReaderTopBar` 保留自身返回（原有沉浸规则不变）。

### D4. macOS 红绿灯与头部控件对齐

- `DesktopSidebarHeader` 里红绿灯槽（宽 `macTrafficLightsWidth`=68）与三个控件共用同一 header 行；给 macOS Runner 增加/扩展 MethodChannel（如 `setTrafficLightsFrame` 或偏移参数），在侧栏悬浮面板顶部 `sm` 内嵌下把红绿灯垂直中心对齐到控件中心（实测目标或原生读取 `NSWindow` 坐标系换算）；侧栏隐藏/恢复时与原生 `setTrafficLightsVisible` 协同。
- `DesktopWorkspaceNavControls` 统一命中区与图标后，侧栏开关/后退/前进在同一水平中心线，且 `titleBarHeight` 行高不变。
- macOS 原生改动在 Linux 上无法实机验证，需在交付摘要中注明「macOS 红绿灯对齐待 owner 实机复验」，并提供 Dart 侧可测部分（布局/按钮几何/通道调用以 mock 验证）。

## Risks / Trade-offs

- 页面头部布局变化会影响现有测试的几何/额外行断言（如 `details_wide_layout_test`、`workspace_floating_nav_test`、`shell_page_back_test`、`vertical_tab_list_test` 等），需按新规则更新而非放宽行为断言。
- 头部 `DragToMoveArea` 与页面标题点击/按钮可能竞争手势，需要明确命中顺序并用 widget 测试验证点击不被吞。
- 阅读器退出语义若壳层 pop 与 `onExit` 不完全等价，必须修复后才能隐藏返回键，否则会丢保存；作为该卡首要核对项。
- macOS 原生红绿灯偏移无法在 Linux CI 实测，需 owner 实机复验后记入交付。
