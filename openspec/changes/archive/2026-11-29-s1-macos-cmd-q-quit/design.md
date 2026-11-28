# Design

## Context

快捷键体系是 `lib/foundation/shortcuts/shortcut_registry.dart` 中的动作注册表：每个动作有 id、标题、上下文（global/reader）、默认绑定与 macOS 绑定，由 `GlobalShortcutTarget.invokeShortcut` 分发。macOS 菜单由 `DesktopApplicationMenuBar` 以 `PlatformMenuBar` 渲染原生菜单，并声明 `shortcut` 加速键来显示快捷键。

当前 macOS `MainMenu.xib` 里还有系统 `Quit APP_NAME`（`keyEquivalent="q"`），与 Flutter 渲染的「Quit Venera-PC」菜单并存。需要确认哪一个实际生效，并统一为一条路径。

## Decisions

### 1. 用注册表动作 `app.quit` 作为唯一入口

新增全局动作 `app.quit`，`defaultBindings` 为空、`macOSBindings` 为 `SingleActivator(LogicalKeyboardKey.keyQ, meta: true)`，`runner` 为新增的 `ShortcutCommand.quit`；`GlobalShortcutTarget` 对应分支调用 `windowManager.close()`。这样 ⌘Q 与其他 macOS 全局动作（如 `app.toggleRightSidebar` 的 ⌥⌘B）走同一解析、捕获与设置持久化路径，并在快捷键设置页可见、可改、可检测冲突。

### 2. 菜单项改走 Dart 菜单动作

macOS「Quit Venera-PC」的 `onSelected` 改为 `menuAction('app.quit', () => windowManager.close())`，并声明 `shortcut('app.quit')` 以显示 ⌘Q。`menuAction` 已处理快捷键捕获期间的挂起，避免捕获时菜单加速键绕过保护。

### 3. 原生 xib 菜单处理

实现时先核对：若 `MainMenu.xib` 的 `Quit APP_NAME` 仍是唯一实际生效项（例如 Flutter 菜单不可见），则保留 xib 行为但去掉与 Flutter 重复的 Quit 菜单项；若 Flutter 菜单已接管，则从 xib 移除 `Quit APP_NAME` 或改为不可用，避免双入口。无论哪种，最终只保留一个可见的 Quit 项、一个关闭路径，并由测试锁定“不会出现双退出入口”。

### 4. 输入保护沿用既有逻辑

`_GlobalShortcutManager.handleKeypress` 已在 `shortcutCaptureOwner` 非空或 `shortcutTextInputFocused()` 时忽略按键；`app.quit` 自然继承该保护，无需额外分支。

## Risks / Trade-offs

- [依赖 windowManager.close 的既有生命周期] → 不新增第二条退出路径；测试覆盖“菜单项与快捷键都调用同一 close”。
- [用户自定义快捷键可能与既有 ⌘Q 冲突] → 使用现有冲突检测；⌘Q 作为 macOS 默认绑定可被改绑但默认可见。
- [xib 与 Flutter 菜单同时存在导致双入口] → 实现时用测试或人工核对确定唯一入口，交付说明写清。

## Migration Plan

无数据迁移；纯快捷键/菜单行为变更。发布后 macOS 用户可直接使用 ⌘Q。
