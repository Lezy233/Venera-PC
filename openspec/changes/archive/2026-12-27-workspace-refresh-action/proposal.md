# Proposal

## Why

owner 2026-12-27 要求：侧边栏顶端新增与后退/前进匹配的第四个「刷新」按钮，重新加载当前页面。当前侧栏头部与折叠胶囊只有侧栏开关/后退/前进，页面各自刷新入口缺失。

## What Changes

- `DesktopWorkspaceNavControls` 增加第四个按钮「刷新」（`Icons.refresh`），与侧栏开关/后退/前进统一 40×36 命中区、18px 图标、同一垂直中心；折叠悬浮导航胶囊同步包含四个按钮。
- 胶囊几何 token 更新：`AppSizes.floatingNavWidth` 128→168、`floatingNavLeadingInset` 136→176；受影响页面头部避让、阅读器顶栏、自定义左栏/设置/收藏面板与测试同步。
- 工作区增加“当前页面刷新”动作通道：当前激活标签的最顶层路由可注册刷新处理；`LoadingState` 系列页面重新加载数据（走现有加载帧，不 pop/push 路由），阅读器非沉浸时重新加载当前章节；无处理器的页面刷新按钮禁用。
- 刷新 MUST 不改变路由栈、前进/后退历史、标签顺序/标题/激活状态或工作区现场；刷新进行中重复点击忽略。
- 更新设计契约与正式 spec（`design-system/desktop-shell`、`workspace/vertical-tabs`、新增 `workspace/refresh`）。

## Capabilities

### New Capabilities

- `workspace/refresh`：侧栏刷新入口与当前页面刷新语义。

### Modified Capabilities

- `design-system/desktop-shell`：折叠胶囊与侧栏头部导航控件从三按钮扩为四按钮（宽度/避让 token 更新）。
- `workspace/vertical-tabs`：侧边标签模式平台顶栏适配纳入刷新按钮。

## Impact

- `lib/design_system/tokens.dart`、`lib/components/desktop_top_bar.dart`、`lib/components/bookshelf_workspace.dart`、`lib/components/floating_nav_scope.dart`、`lib/app_shell/workspace/desktop_workspace.dart`、`lib/components/desktop_chrome.dart`、`lib/components/loading.dart`、页面刷新注册（各主页面/阅读器）、`assets/translation.json` 与大量几何/头部避让测试。
