# Tasks

> 环境：`export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897`，Flutter 用 fvm 3.47.7（`.fvmrc`）。
> 顺序要求：先摸清事件与现状（1.x），再建历史模型与入口（2.x），手势最后接入，避免用「手势不灵」掩盖历史模型缺陷。

## 1. 现状与事件核查

- [x] 1.1 记录现状：`DesktopWorkspaceActions` 只有 `back`；`window_frame.dart` 的 Back 按钮无禁用态；`desktop_menus.dart` 的「Back」直接 `chrome.goBack`；`shortcut_registry.dart` 只有 `workspace.back`（Alt+Left）；`Navigator` 无前进能力；`edge_back_gesture.dart` 是单指针边缘手势。把行号与结论写入交付说明。验收点：结论覆盖上述五处，可逐条复核。
- [x] 1.2 实测触控板事件（macOS 主验收环境）：在双指左右滑动时打印收到的 `PointerPanZoom*`（`pan`、`scale`、`timeStamp`），并确认普通滚动是否走 `PointerScrollEvent`。验收点：交付说明附一次事件序列记录；记录 scale 是否为 1、横向/纵向 pan 的典型值。
- [x] 1.3 实测冲突场景的事件与通知：gallery 横向翻页、连续阅读纵向滚动、`photo_view` 双指缩放时，分别会发出哪些 `PointerPanZoom*` 与 `ScrollNotification`（横向/纵向）。验收点：给出「用什么条件可以可靠区分导航手势与滚动/缩放」的证据，作为 2.6 仲裁规则的依据。
- [x] 1.4 记录 Windows/Linux 的现状（若可运行）：触控板双指滑动是否产生 pan-zoom，还是只有 `PointerScrollEvent`。验收点：写明平台结论；无法实测时明确标注「未实测」并保留为已知限制。

## 2. 实现

- [x] 2.1 前进历史模型：`_RuntimeTab` 增加运行时 `forward` 列表与 `_pendingBack`；`back()` 仅在真正发生 pop 时把被弹出的 `WorkspaceRouteRecord` 入栈；辅助页/临时预览不入栈。验收点：`WorkspaceTabRecord` 的持久化字段零变化。
- [x] 2.2 清空规则：`didPush`（非前进自身触发）、`didRemove`/`didReplace`、根导航 `popUntil`、关闭标签、`_pendingBack` 被 `PopScope` 拒绝时，都不产生或清空前进历史；`_pendingBack` 在帧末兜底清除。验收点：设计里列的每个分支都有对应代码路径与测试。
- [x] 2.3 可用性发布：`DesktopChromeController` 新增 `canGoBack`/`canForward` 与 `setNavigationAvailability`，在 `_changed`/`_scheduleSync`/标签激活/前进栈变化后刷新；`DesktopWorkspaceActions` 增加 `forward`。验收点：切换标签时可用性随之变化，不串标签。
- [x] 2.4 顶栏与工具栏按钮：`window_frame.dart` 与 `bookshelf_workspace.dart` 的 Back 旁增加 Forward `IconButton`（tooltip「Go forward」），不可用时 `onPressed: null` 且颜色走 `disabledForeground`；Back 同步接入禁用态。验收点：不可用时按钮仍占位可见，不出现 `SizedBox.shrink`。
- [x] 2.5 菜单：`desktop_menus.dart` 的导航组增加「Go forward」，Back/Forward 不可用时 `onSelected: null`（与既有「Left sidebar」同样的禁用写法）；加速键用 `shortcut('workspace.forward')`，输入/捕获保护沿用 `menuAction`。验收点：菜单项在不可用时呈禁用且不响应加速键。
- [x] 2.6 快捷键：`shortcut_registry.dart` 新增 `workspace.forward`（global、默认 Alt+Right、macOS 同键），`ShortcutCommand.forward` + `global_shortcuts.dart` 分发到 `chrome.workspaceActions?.forward()`；同步更新 `test/foundation/shortcuts/shortcut_registry_test.dart` 的动作计数与绑定断言。验收点：非 macOS 与 macOS 解析一致；计数断言同步更新而非放松。
- [ ] 2.7 手势组件：新增 `lib/foundation/trackpad_swipe.dart`，规则以 design §9.2 为准（只处理 pan-zoom；`|scale-1| > 0.02` 取消；`|dy| >= |dx|` 不触发；`|dx| >= 80` 且水平主导为候选；**新增排他条件：非阅读器路由 + 边缘 24px 内起手**），在工作区内容区包裹，`enabled` 绑定可用性与「无模态/无标签拖拽」。验收点：不监听 `PointerScrollEvent`；回调每次手势最多一次；gallery 横向翻页（实测 pan.x 可达 399）不得触发导航。
- [ ] 2.8 文案：新增「Go forward」词条，`assets/translation.json` 补 zh_CN「前进」与 zh_TW「前進」；确认「Back」（zh_CN「后退」/zh_TW「後退」）已存在、不重复添加。验收点：两语言同时存在；无硬编码中英文。

## 3. 测试

- [x] 3.1 历史模型：后退 → 前进可用 → 前进恢复页面；再次后退/前进顺序正确（A→B→C 连续后退两次再前进两次）。验收点：顺序断言，不只断言布尔值。
- [x] 3.2 清空规则：后退后打开新页面 → 前进不可用；切换根页面后再操作 → 无残留前进；关闭标签后其它标签无变化。验收点：三条用例。
- [x] 3.3 拦截场景：模拟页面拦截后退（无 pop 发生）→ 前进历史不增加，随后一次正常后退仍能正确记录。验收点：覆盖 `_pendingBack` 泄漏。
- [x] 3.4 可用性 UI：栈底时 Back 置灰、未后退时 Forward 置灰；后退一次后 Forward 变为可用；菜单项与按钮状态一致。验收点：断言 `IconButton.onPressed == null` 与菜单 `onSelected == null`，并断言控件未被移除。
- [x] 3.5 快捷键：Alt+Right 触发前进、Alt+Left 仍后退；输入框聚焦/捕获时都不触发；动作计数测试更新后全绿。验收点：四条断言。
- [ ] 3.6 手势单元/widget：pan-zoom 右滑触发一次后退、左滑触发一次前进；`|dx| < 80` 或水平非主导不触发；`scale != 1` 不触发；手势期间出现横向滚动不触发；`PointerScrollEvent` 不触发；标签拖拽中不触发。验收点：覆盖 6 类仲裁，每类一条用例。
- [ ] 3.7 保护回归：`workspace_history_test.dart`、`workspace_keyboard_test.dart`、`keyboard_shortcuts_test.dart`、`bookshelf_workspace_test.dart`、`desktop_top_bar_test.dart`、`test/foundation/edge_back_gesture_test.dart`（确保单指针边缘手势未被影响）全绿，零新增 skip。验收点：命令与计数写入交付说明。

## 4. 自检与交付

- [ ] 4.1 `fvm flutter analyze --fatal-infos --fatal-warnings` 保持 0 项（先在 `tool/code_audit` 执行 `dart pub get --enforce-lockfile`）。验收点：0 项。
- [ ] 4.2 `git diff --check` 干净；`pubspec.lock` 零差异；`WorkspaceTabRecord`/`WorkspaceRecord` 的 JSON 字段零变化（前进历史不持久化）。验收点：三项均确认。
- [ ] 4.3 编写 `delivery.md`：现状与事件证据、改动文件、命令与计数、平台限制（Windows/Linux 触控板未验证/不生效）、手势仲裁实际观察。验收点：含以上五节。

## 5. 真实入口验收（待 owner）

- [x] 5.1 macOS 实机：搜索→详情→后退→前进→再后退，确认按钮与菜单可用性同步；Alt+Right/Alt+Left 同效；根部与无前进时按钮置灰。验收点：与 spec 场景逐条一致。
- [ ] 5.2 macOS 触控板实机：双指右滑后退、左滑前进；在 gallery 横向翻页、图片缩放、纵向连续阅读中确认导航不被误触发。验收点：三类冲突场景各记录一次观察结果。
- [x] 5.3 记录 Windows 实测结论（若可运行）或在 delivery 标注未验证，并在 BACKLOG 登记「Windows/Linux 触控板前进手势」待补项（由 architect 维护，不在本 change 改 BACKLOG 正文）。
