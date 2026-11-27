# Tasks

## 1. 现状核对

- [ ] 1.1 核对 macOS 实际菜单：`MainMenu.xib` 的 `Quit APP_NAME` 与 `DesktopApplicationMenuBar` 的「Quit Venera-PC」是否同时可见/同时生效；记录当前 ⌘Q 的真实行为（退出/无反应/重复触发），作为实现依据写入交付说明。

## 2. 实现

- [ ] 2.1 在 `shortcut_registry.dart` 新增 `app.quit` 动作（global、macOS ⌘Q、`ShortcutCommand.quit`），`GlobalShortcutTarget` 分发到 `windowManager.close()`；非 macOS 平台不新增默认绑定。
- [ ] 2.2 macOS「Quit Venera-PC」菜单项改为 `menuAction('app.quit', …)` 并显示 `shortcut('app.quit')`；按 1.1 结论处理 `MainMenu.xib` 的 `Quit APP_NAME`，确保只有一个可见退出入口。
- [ ] 2.3 若新增动作标题需要用户可见文案，补 `.tl` 与 `assets/translation.json` 的 zh_CN/zh_TW 词条。

## 3. 测试与验证

- [ ] 3.1 新增/更新测试：⌘Q 触发 `windowManager.close` 一次；菜单项与快捷键走同一路径；输入框聚焦与快捷键捕获时不退出；Windows/Linux 绑定集合不含 ⌘Q。
- [ ] 3.2 复跑 `keyboard_shortcuts_test.dart` 全文件与快捷键相关保护测试；`flutter analyze --fatal-infos --fatal-warnings` 保持 0；`git diff --check` 干净。
- [ ] 3.3 编写 delivery.md（现状核对结论、改动文件、命令与计数、局限：macOS 实机快捷键需 owner 验收）。

## Workflow follow-up

- owner 在 macOS 实机验收 ⌘Q 与菜单显示；验收通过后归档并将 `shell/quit-shortcut` 合入正式 specs。
