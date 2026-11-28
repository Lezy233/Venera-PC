# Tasks

## 1. 现状核对

- [x] 1.1 核对 macOS 实际菜单：`MainMenu.xib` 的 `Quit APP_NAME` 与 `DesktopApplicationMenuBar` 的「Quit Venera-PC」是否同时可见/同时生效；记录当前 ⌘Q 的真实行为（退出/无反应/重复触发），作为实现依据写入交付说明。备注：静态核对（本机 Linux）——xib 为模板残留 `Quit APP_NAME` 占位（⌘Q → `terminate:`），而引擎 `FlutterMenuPlugin` 以 Dart 菜单整体替换 `NSApp.mainMenu`，故 owner 看到的是 Dart 的「Quit Venera-PC」；该菜单无加速键、注册表也无退出动作，⌘Q 既不是原生加速键也不会命中全局动作 → 表现为无反应。macOS 实机复核待 owner，见 delivery.md §1。

## 2. 实现

- [x] 2.1 在 `shortcut_registry.dart` 新增 `app.quit` 动作（global、macOS ⌘Q、`ShortcutCommand.quit`），`GlobalShortcutTarget` 分发到 `windowManager.close()`；非 macOS 平台不新增默认绑定。备注：`defaultBindings` 为空、`macOSBindings=[SingleActivator(keyQ, meta: true)]`；`global_shortcuts.dart` 新增 `quit` 分支调用 `windowManager.close()`；测试断言非 macOS 解析为空。
- [x] 2.2 macOS「Quit Venera-PC」菜单项改为 `menuAction('app.quit', …)` 并显示 `shortcut('app.quit')`；按 1.1 结论处理 `MainMenu.xib` 的 `Quit APP_NAME`，确保只有一个可见退出入口。备注：菜单项现为 `shortcut('app.quit')` + `menuAction('app.quit', () => windowManager.close())`，继承捕获与输入保护；按 1.1 移除 xib 的 `Quit APP_NAME` 及其分隔线（`PlatformMenuBar` 已整体替换原生菜单，保留即第二条 `terminate:` 路径）；测试锁定 xib 无 q 加速键、Dart 菜单只有 1 个 Quit 项。
- [x] 2.3 若新增动作标题需要用户可见文案，补 `.tl` 与 `assets/translation.json` 的 zh_CN/zh_TW 词条。备注：标题复用既有 `Quit Venera-PC`，zh_CN（第 1033 行）与 zh_TW（第 2168 行）词条均已存在，`translation.json` 无需改动。

## 3. 测试与验证

- [x] 3.1 新增/更新测试：⌘Q 触发 `windowManager.close` 一次；菜单项与快捷键走同一路径；输入框聚焦与快捷键捕获时不退出；Windows/Linux 绑定集合不含 ⌘Q。备注：新增 macOS 退出用例（mock `MethodChannel('window_manager')` 计 `close` 次数）与 xib 单一入口用例；`shortcut_registry_test` 补 macOS `meta+q` / 非 macOS 空绑定并更新动作计数 20→21、global 13→14。
- [x] 3.2 复跑 `keyboard_shortcuts_test.dart` 全文件与快捷键相关保护测试；`flutter analyze --fatal-infos --fatal-warnings` 保持 0；`git diff --check` 干净。备注：`fvm flutter test --no-pub test/foundation/shortcuts/shortcut_registry_test.dart test/app_shell/keyboard_shortcuts_test.dart` → 14 通过 / 0 失败 / 0 skip；`fvm dart analyze --fatal-infos --fatal-warnings .` → 0；`git diff --check` 通过。
- [x] 3.3 编写 delivery.md（现状核对结论、改动文件、命令与计数、局限：macOS 实机快捷键需 owner 验收）。备注：`openspec/changes/s1-macos-cmd-q-quit/delivery.md` 已写，含 §1 现状核对、§2 改动文件、§3 测试与自检、§4 取舍与局限。

## Workflow follow-up

- owner 在 macOS 实机验收 ⌘Q 与菜单显示；验收通过后归档并将 `shell/quit-shortcut` 合入正式 specs。
