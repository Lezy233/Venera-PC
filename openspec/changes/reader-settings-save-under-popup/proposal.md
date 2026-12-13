# Proposal

## Why

owner 在 macOS 实机验收时发现：漫画阅读页 → 快捷设置面板里的**所有**设置都改不动；从该面板进入的「全部设置」里同样改不动。只有在应用左下角的「设置」里改才生效。初看像是「跳过首页」一项的 bug，实际是整条设置写入通道在阅读器上下文里被静默掐断。

2026-12-13 的只读调查（`tmp/reader-settings-investigation.md`）定位到根因，且 owner 复现确认：

1. 阅读页在 workspace tab 里，设置侧栏是 `SideBarRoute`（`PopupRoute`）。
2. 侧栏一压栈，`_WorkspaceObserver` 就把阅读页的 binding 置 `active=false`（`lib/app_shell/workspace/desktop_workspace.dart:665-668, 689-696, 738-745`）。
3. 阅读页随即 `imageWork.holdForExit()`（`lib/features/reader/reader_page.dart:223`）。
4. `SettingsSaveScope` 给快捷面板和「全部设置」传的正是这个 work（`lib/features/reader/settings_panel.dart:29-54`）。
5. `ImageWork.start()` 在 `_holds` 非空时返回 null（`lib/foundation/image_work.dart:42`）。
6. `saveSetting` 于是在 `lib/components/settings_save_state.dart:136-137` 直接 `return false` —— **不落盘、不报错、没有 Retry、没有提示**。

左下角「设置」不受影响：那一页没有 `SettingsSaveScope`，`_work == null`，不走这道门。

测试为什么没发现：`test/features/reader/quick_settings_panel_test.dart:76` 用的是没有 hold 的裸 `ImageWork`，从来没模拟「侧栏压栈导致 work 被 hold」这条真实路径。

## What Changes

- 阅读器上下文的设置写入 SHALL NOT 因「阅读页被浮层暂时压住」而失败。
- 设置写入失败 MUST NOT 静默：要么成功落盘，要么给出可见反馈并保留重试入口。
- 侧栏/浮层打开期间，设置侧栏与「全部设置」里的**所有**受控项 SHALL 可正常读写（不是只修「跳过首页」一项）。
- 新增回归测试：在「侧栏已压栈、reader work 处于 held」的状态下写一条 reader 偏好，断言值真的落盘且控件回显。

## Capabilities

### New Capabilities

- `reader/settings-save-availability`: 规定阅读器上下文的设置写入可用性——浮层不构成写入禁止，写入失败不得静默。

### Modified Capabilities

无。阅读器设置的作用域层级（comic > device > global，preset 叠加）保持不变。

## Impact

- 影响 `lib/features/reader/settings_panel.dart`、`lib/app_shell/workspace/desktop_workspace.dart`（observer 的 active 判定）、可能涉及 `lib/components/settings_save_state.dart` 的门控语义。
- 影响全部阅读器内设置调用点（快捷面板 + 全部设置是同一批 store）。
- 不改 `pubspec.*`、不改数据格式、不新增翻译词条（失败提示如需新文案必须同时补 zh_CN/zh_TW）。
- 风险：`ImageWork` 的 hold 原本用于「退出前等待图片加载完」，放宽它可能影响退出时序，需单独验证「关闭窗口时仍在加载图片」的行为不变。

## Out of Scope

- 不改 preset 的层级语义（另有次级不对称：preset 写入提前 return 绕过 comic `enabled=true`，读侧被 `enabled` 门挡住，见 investigation #2；如需处理另立 change）。
- 不改设置面板的布局与信息架构。
- 不动全局设置页（左下角）的任何行为。
