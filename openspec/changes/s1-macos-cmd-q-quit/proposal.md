# Proposal

## Why

owner 反馈 macOS 上缺少 ⌘Q 退出快捷键：应用菜单里的「Quit Venera-PC」没有加速键，`macOS/Runner/Base.lproj/MainMenu.xib` 的系统 `Quit APP_NAME`（`keyEquivalent="q"`）与 Flutter 自绘菜单并存，实际按键行为不确定。macOS 用户依赖 ⌘Q 退出，缺失会被视为平台礼仪缺陷。

## What Changes

- 在快捷键动作注册表新增全局动作 `app.quit`（默认 ⌘Q，仅 macOS 生效），由 `GlobalShortcutTarget` 调用 `windowManager.close()`，与现有「Quit Venera-PC」菜单项走同一退出路径。
- macOS 的「Quit Venera-PC」菜单项显示 ⌘Q 加速键，并统一由 Dart 侧 `menuAction('app.quit', …)` 触发，避免系统菜单与 Flutter 菜单双路径。
- 输入框聚焦或快捷键捕获（`shortcutCaptureOwner`）时不触发⌘Q，与其他全局动作一致。
- 更新快捷键设置页可见动作、冲突检测与 `keyboard_shortcuts_test` 断言。

## Capabilities

### New Capabilities

- `shell/quit-shortcut`: 规定 macOS 退出应用快捷键的行为、菜单一致性、输入保护与其他平台不变。

### Modified Capabilities

无；现有快捷键注册表、菜单与窗口关闭路径保持语义。

## Impact

- 影响 `lib/foundation/shortcuts/shortcut_registry.dart`、`lib/app_shell/global_shortcuts.dart`、`lib/app_shell/desktop_menus.dart`，可能影响 `assets/translation.json`（新动作标题）与 `test/app_shell/keyboard_shortcuts_test.dart`。
- 不影响 Windows/Linux 现有菜单与快捷键；不改 bundle id、数据目录或 `pubspec.lock`。

## Out of Scope

- 不实现“退出前确认对话框”或未保存状态拦截（退出仍走既有 `windowManager.close()` 生命周期）。
- 不为 Windows/Linux 添加 Alt+F4 等平台级退出快捷键（系统已提供）。
- 不改 macOS 原生菜单的其余项。
