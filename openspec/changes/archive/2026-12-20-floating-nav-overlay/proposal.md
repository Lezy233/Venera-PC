# Proposal

## Why

owner 2026-12-19 实机走查反馈（侧边栏相关）：

1. macOS 左上角原生红绿灯与侧栏头部三个控件不在同一水平线；`DesktopWorkspaceNavControls` 中侧栏开关（18px 图标）与前进/后退（默认 24px 图标）尺寸不统一，视觉不齐。
2. 折叠侧边标签栏后，悬浮三键（侧栏开关/后退/前进）被当作独占一行的顶栏处理：`BookshelfWorkspace` 给整个内容加 52px 顶部留白，页面自己的顶栏（含「更多」）被推到下一行；空出的条不是窗口拖动区，不能拖窗；内容区高度被白吃 52px；阅读器仍保留自己的返回键，形成双返回键。

owner 已确认方案：胶囊不占行，改为 overlay 与页面头部共享同一行；页面头部左侧避让胶囊；顶栏可拖窗；阅读器与壳层返回去重。

## What Changes

- 新增 `AppSizes.navControlWidth`（40）、`floatingNavWidth`（128）、`floatingNavLeadingInset`（136）；`DesktopWorkspaceNavControls` 三个控件统一命中区 40×36、图标 18px、同一垂直中心。
- macOS 原生侧把红绿灯垂直中心对齐到侧栏头部控件中心（原生位置/偏移由 macOS Runner 调整，不再靠肉眼）。
- 折叠胶囊作为 overlay 留在内容左上（不再给内容加 52 顶部占位）；`Appbar`/`SliverAppbar` 及阅读器顶栏在胶囊可见时 leading 侧让出 `floatingNavLeadingInset`（136），右 Actions 与胶囊同一行。
- 页面头部空白带与胶囊空白区域支持 `DragToMoveArea` 拖窗，按钮/交互控件优先命中。
- 阅读器顶栏在 `shellProvidesPageBack` 时隐藏自身返回按钮并左侧避让胶囊；壳层返回执行与 `reader.onExit` 等价的退出（含保存/守卫），沉浸阅读仍隐藏胶囊。

## Capabilities

### Modified Capabilities

- `design-system/desktop-shell`：折叠悬浮导航组改 overlay+头部避让；新增页面头部避让/拖窗与头部控件/红绿灯对齐要求。
- `shell/bookshelf-workspace`：侧栏悬浮面板与折叠导航组不再预留 52 顶部留白，改由页面头部避让。
- `reader/chrome`：阅读器顶栏与悬浮导航组共行，壳层返回时不再渲染自身返回键。

## Impact

- `lib/components/desktop_top_bar.dart`、`bookshelf_workspace.dart`、`appbar.dart`、`window_frame.dart`、`lib/features/reader/top_bar.dart`/`scaffold.dart`、`lib/design_system/tokens.dart`、`macos/Runner/AppDelegate.swift` 等。
- 测试：新增/更新壳层、页头、阅读器返回与胶囊几何用例；全量 `tool/test.sh` 与 analyze 0。
