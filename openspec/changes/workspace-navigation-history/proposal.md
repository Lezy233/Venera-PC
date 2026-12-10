# Proposal

## Why

工作区目前只有「后退」：`workspace.back`（Alt+Left）、顶栏返回按钮与 macOS 菜单「Back」都走 `DesktopWorkspaceState.back()` → `Navigator.maybePop()`。`workspace/tabs` 也只规定返回关系，没有前进。owner 要求：

1. 新增前进功能，无法前进时按钮置灰；
2. 手势支持：双指右滑回退、双指左滑前进。

现状核对：`DesktopWorkspaceActions` 只有 `back`；`window_frame.dart` 只有一个永久可用的 Back 按钮；`shortcut_registry.dart` 只有 `workspace.back`；没有任何后退/前进历史模型（Flutter `Navigator` 只有 pop，没有 forward）。因此这不是「加个按钮」，而是要先建立每标签的前进历史与可用性状态，再把按钮、菜单、快捷键、手势统一挂上去。

同时新增手势必须避免与阅读器已有的双指语义冲突：`continuous_view.dart` 用 `PointerPanZoom` 做纵向滚动、`packages/photo_view` 用 pan-zoom 做缩放、gallery 模式用横向滚动翻页。

## What Changes

- 每个标签维护独立的后退/前进历史：后退把当前页面记入前进历史；前进重新打开该页面；任何新的导航（push / 切根页面 / 关闭）清空前进历史。
- 新增 `workspace.forward` 动作（默认 Alt+Right）、顶栏「前进」按钮、macOS 菜单「Go forward」，与后退走同一套可用性判定。
- 后退/前进在不可用时 MUST 显示为禁用态（`disabledForeground`）并保留可见，MUST NOT 用 `SizedBox.shrink` 消失；菜单项同理置灰。
- 双指右滑 = 后退，双指左滑 = 前进；仅在对应方向可用时触发；带位移阈值与水平主导判定。
- 手势冲突仲裁：横向可滚动区域正在滚动、图片缩放中、标签拖动中、弹出菜单/对话框打开、文本选择拖动时不触发导航。
- 手势只识别触控板 pan-zoom 事件序列；Windows/Linux 的滚轮（`PointerScrollEvent`）MUST NOT 被解释为导航手势。
- 新增回归：每标签前进历史（含「新导航清空」）、可用性状态发布、按钮/菜单禁用、快捷键动作计数、手势阈值与冲突仲裁、非 pan-zoom 平台零触发。

## Capabilities

### New Capabilities

- `workspace/navigation-history`: 规定每标签后退/前进历史、可用性状态、入口一致性（按钮/菜单/快捷键/手势）与手势冲突仲裁。

### Modified Capabilities

无。`workspace/tabs` 的标签身份、现场恢复与关闭策略不变；本 change 只增加历史与手势入口。

## Impact

- 影响 `lib/app_shell/workspace/desktop_workspace.dart`（前进栈与 `back`/`forward`）、`lib/components/desktop_chrome.dart`（`DesktopWorkspaceActions` 增加 `forward` 与可用性状态）、`lib/components/window_frame.dart` 与 `lib/components/bookshelf_workspace.dart`（前进按钮与置灰）、`lib/app_shell/desktop_menus.dart`（菜单项）、`lib/foundation/shortcuts/shortcut_registry.dart` 与 `lib/app_shell/global_shortcuts.dart`（动作）、新增手势组件文件。
- 测试影响：`test/app_shell/workspace_history_test.dart`、`workspace_keyboard_test.dart`、`keyboard_shortcuts_test.dart`、`test/foundation/shortcuts/shortcut_registry_test.dart`、`test/app_shell/bookshelf_workspace_test.dart`、`desktop_top_bar_test.dart`。
- 文案：`Back`（zh_CN「后退」/zh_TW「後退」）已存在；新增「Go forward」需要补 zh_CN「前进」/zh_TW「前進」。
- 不改 `pubspec.yaml`/`pubspec.lock`；不改工作区记录持久化格式（前进历史只存在于当前会话）。

## Out of Scope

- 不把前进历史持久化到工作区快照（重启后前进历史为空，与浏览器会话一致）。
- 不改阅读器内部翻页/章节导航的历史语义；手势在阅读器内只复用工作区后退/前进。
- 不支持触屏双指手势与移动端（移动端不是设计中心）；Windows/Linux 触控板若无 pan-zoom 事件则不启用该手势。
- 不改标签关闭策略（最近浏览 / 左 / 右）与 `workspace.back` 的既有默认键位。
