# Delivery — s1-macos-cmd-q-quit

状态：实现与自检完成，**未提交**，等待 architect 复核与 owner macOS 实机验收。

## 1. 现状核对（tasks 1.1）

本机为 Linux，无法执行 macOS 二进制，以下为仓库静态核对结论：

- `macos/Runner/Base.lproj/MainMenu.xib` 仍是 Flutter 模板原样：App 菜单最后一项是占位标题 `Quit APP_NAME`，`keyEquivalent="q"`，action 为 `terminate:`（直接终止进程，不经过 `windowManager.close()`）。
- Flutter 侧 `lib/app_shell/desktop_menus.dart` 用 `PlatformMenuBar` 渲染原生菜单。引擎 `FlutterMenuPlugin` 以 Dart 菜单**整体替换** `NSApp.mainMenu`（不是追加），所以 `PlatformMenuBar` 挂载后 xib 的整套菜单不再可见——owner 看到的是 Dart 的「Quit Venera-PC」，而不是占位标题 `Quit APP_NAME`。这与 proposal 记录的 owner 反馈（菜单里有「Quit Venera-PC」但没有 ⌘Q）一致。
- 替换前 Dart 的「Quit Venera-PC」没有 `shortcut:`，动作注册表也没有退出动作，因此 ⌘Q 既不是原生加速键，也不会命中任何 Flutter 全局动作 → 实际表现为**按下无反应**（不是重复触发）。
- 结论：唯一缺失的是「一个显示 ⌘Q 的入口 + 对应的关闭动作」，xib 的 `terminate:` 在正常运行时不可达，属于模板残留而非第二条活跃路径。
- **macOS 实机行为（是否一次即退出、菜单是否显示 ⌘Q）仍需 owner 验收**，本交付只提供静态结论与自动化覆盖。

## 2. 改动文件

| 文件 | 改动 |
|------|------|
| `lib/foundation/shortcuts/shortcut_registry.dart` | 新增 `ShortcutCommand.quit` 与动作 `app.quit`（global、默认绑定为空、`macOSBindings` = ⌘Q），标题复用既有词条 `Quit Venera-PC` |
| `lib/app_shell/global_shortcuts.dart` | `GlobalShortcutTarget` 新增 `quit` 分支 → `windowManager.close()`（与菜单同一路径） |
| `lib/app_shell/desktop_menus.dart` | macOS「Quit Venera-PC」加 `shortcut('app.quit')`，`onSelected` 改为 `menuAction('app.quit', () => windowManager.close())`，继承捕获/输入保护 |
| `macos/Runner/Base.lproj/MainMenu.xib` | 移除模板残留的 `Quit APP_NAME`（`keyEquivalent="q"` → `terminate:`）及其前置分隔线，保证只有一个退出入口定义 |
| `test/foundation/shortcuts/shortcut_registry_test.dart` | 动作总数 20→21、global 动作 13→14；新增 `app.quit` 在 macOS 为 `meta+q`、在 Windows/Linux 为空的断言 |
| `test/app_shell/keyboard_shortcuts_test.dart` | 新增 macOS 退出用例与 xib 单一入口用例（详见 §3） |
| `assets/translation.json` | 未改：`Quit Venera-PC` 的 zh_CN（第 1033 行）与 zh_TW（第 2168 行）词条已存在 |

未改：`pubspec.yaml`、`pubspec.lock`、bundle id、数据目录、正式 specs、proposal/design/spec delta 的契约内容。

## 3. 测试与自检（tasks 3.1 / 3.2）

`test/app_shell/keyboard_shortcuts_test.dart` 新增：

| 用例 | 断言 |
|------|------|
| `macOS quit binds Cmd+Q and shares the single windowManager close path` | macOS 解析为 `meta+q`；Windows/Linux 解析为空；菜单中「Quit Venera-PC」仅 1 项且带 ⌘Q（非 macOS 无加速键）；点击菜单项调用 `window_manager#close` 一次；`app.quit` runner 经 `GlobalShortcutTarget` 同样调用 `close`（同一路径）；`shortcutCaptureOwner` 非空时加速键为空且过期回调不退出；文本输入聚焦时加速键为空、过期回调不退出、显式点击仍退出 |
| `macOS MainMenu.xib keeps no competing quit accelerator` | `MainMenu.xib` 不含 `Quit APP_NAME`，也不含 `keyEquivalent="q"` |

`window_manager` 的 `close` 通过 mock `MethodChannel('window_manager')` 计数，走真实 `windowManager.close()` 调用路径，未引入可注入的测试专用分支。

自检结果：

| 检查 | 命令 | 结果 |
|------|------|------|
| 快捷键相关测试 | `fvm flutter test --no-pub test/foundation/shortcuts/shortcut_registry_test.dart test/app_shell/keyboard_shortcuts_test.dart` | 14 通过 / 0 失败 / 0 skip |
| analyze | `fvm dart analyze --fatal-infos --fatal-warnings .` | 0 问题 |
| 空白检查 | `git diff --check` | 通过 |

## 4. 取舍与局限

- **为何移除 xib 的 Quit**：`PlatformMenuBar` 挂载后 xib 菜单整体被替换，该 `terminate:` 项不可达；保留它只会在 Dart 菜单之外留下第二个退出定义（`terminate:` 绕过 `windowManager.close()` 生命周期），与 design 决策 3 要求的“唯一入口”相悖。代价是：`PlatformMenuBar` 挂载之前的极短窗口（首帧前）应用菜单不再自带 ⌘Q，且没有替代路径。
- **Windows/Linux**：`app.quit` 只提供动作，不设默认绑定（解析结果为空），系统 Alt+F4/窗口关闭等既有退出方式不变；该动作在非 macOS 的快捷键设置页显示为「No shortcut」，用户可自行绑定。
- **未验证**：macOS 实机按下 ⌘Q 是否一次即退出、菜单是否显示 ⌘Q、以及退出是否走 `windowManager.close()` 的既有生命周期（不写测试数据）。需 owner 在 macOS 实机验收。
