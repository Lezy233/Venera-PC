# Tasks

## 1. 核对与对照表

- [ ] 1.1 列出 `DesktopInlineMenuBar` 的全部菜单项与动作，并逐项核对现有非 macOS 入口（侧栏设置按钮、顶栏侧栏开关/返回、快捷键 Ctrl+, / Ctrl+1–4 / F12 等），输出“原菜单项 → 新入口”对照表；标出无入口项。
- [ ] 1.2 对无入口项决定最小补充位置（优先设置页或既有顶栏控件），并记录到交付说明；不改 macOS 菜单。

## 2. 移除与清理

- [ ] 2.1 移除 `window_frame.dart` 中的 `DesktopInlineMenuBar` 渲染，删除该组件及 `_InlineMenu`/`_InlineItem` 等私有实现；确认无残留引用。
- [ ] 2.2 清理不再使用的 `.tl` 文案与 `assets/translation.json` 词条（仅删除确定不再引用的）；补 1.2 决定需要的新入口及其双中文词条。
- [ ] 2.3 更新引用内联菜单的测试（如有），保留 `keyboard_shortcuts_test` 中对 `DesktopApplicationMenuBar.menus` 的断言；新增测试锁定非 macOS 不渲染内联菜单且关键快捷键仍可触发。

## 3. 验证

- [ ] 3.1 `fvm flutter test --no-pub` 全量通过（0 失败、skip 与基线一致）；`flutter analyze --fatal-infos --fatal-warnings` 保持 0；`git diff --check` 干净。
- [ ] 3.2 在 Linux 构建上实机确认：左上角无菜单按钮、顶栏布局正常、关键操作（设置/导航/侧栏/全屏/返回）可达；记录命令与结果。
- [ ] 3.3 编写 delivery.md：对照表、改动文件、测试计数、Linux 实机结果、macOS 未受影响说明。

## Workflow follow-up

- owner 在 Windows/Linux 实机验收顶栏；验收通过后归档并将 `shell/inline-menu-portability` 合入正式 specs。
