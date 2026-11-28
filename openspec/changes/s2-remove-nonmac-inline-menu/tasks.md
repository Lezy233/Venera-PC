# Tasks

## 1. 核对与对照表

- [x] 1.1 列出 `DesktopInlineMenuBar` 的全部菜单项与动作，并逐项核对现有非 macOS 入口（侧栏设置按钮、顶栏侧栏开关/返回、快捷键 Ctrl+, / Ctrl+1–4 / F12 等），输出“原菜单项 → 新入口”对照表；标出无入口项。备注：对照表见 delivery.md §1。File（设置→侧栏底部设置按钮+Ctrl+,；搜索→顶栏搜索框+Ctrl+F；关闭窗口→标题栏关闭按钮）、View（左右侧栏→`DesktopLayoutControls`+Ctrl+B/Ctrl+Shift+B；全屏→阅读器 F12，壳层无入口）、Navigate（Ctrl+1–4+侧栏导航；返回→顶栏 Back+Alt+←）、Reader（阅读器内手势/底栏）、Help（关于/GitHub→设置→关于）均逐项核对；唯一无壳层入口项为「全屏」。
- [x] 1.2 对无入口项决定最小补充位置（优先设置页或既有顶栏控件），并记录到交付说明；不改 macOS 菜单。备注：选择快捷键而非新增按钮：新增 `app.toggleWindowFullscreen`（global、F11、仅非 macOS 默认绑定），`GlobalShortcutTarget` 分发到既有 `toggleDesktopFullScreen()`；macOS 保持 `macOSBindings: []`，仍用原生菜单 Full Screen，菜单内容零改动。

## 2. 移除与清理

- [x] 2.1 移除 `window_frame.dart` 中的 `DesktopInlineMenuBar` 渲染，删除该组件及 `_InlineMenu`/`_InlineItem` 等私有实现；确认无残留引用。备注：`window_frame.dart` 删除 `if (!App.isMacOS) const DesktopInlineMenuBar(),`；`desktop_top_bar.dart` 删除组件与两个私有类型及 `url_launcher` import；`rg "DesktopInlineMenuBar|_InlineMenu|_InlineItem|Application menu" lib test assets` 仅剩测试里的 `find.byTooltip('Application menu')` 反向断言。
- [x] 2.2 清理不再使用的 `.tl` 文案与 `assets/translation.json` 词条（仅删除确定不再引用的）；补 1.2 决定需要的新入口及其双中文词条。备注：删除仅内联菜单使用的 `"Application menu"` zh_CN/zh_TW 词条；其余菜单文案仍被 macOS `DesktopApplicationMenuBar` 引用而保留；新增 `"Toggle window fullscreen"` → zh_CN「切换窗口全屏」、zh_TW「切換視窗全螢幕」。
- [x] 2.3 更新引用内联菜单的测试（如有），保留 `keyboard_shortcuts_test` 中对 `DesktopApplicationMenuBar.menus` 的断言；新增测试锁定非 macOS 不渲染内联菜单且关键快捷键仍可触发。备注：原测试无内联菜单引用；`keyboard_shortcuts_test` 的 `DesktopApplicationMenuBar.menus` 断言全部保留。新增用例「non-macOS title bar has no inline menu and F11 keeps fullscreen reachable」：WindowFrame 标题栏无 `Application menu` tooltip / `PopupMenuButton` / `Icons.menu`，且 F11 经全局注册表触发 `setFullScreen(true)`。`shortcut_registry_test` 动作计数 21→22、global 14→15，并断言非 macOS 为 `f11`、macOS 为空。

## 3. 验证

- [x] 3.1 `fvm flutter test --no-pub` 全量通过（0 失败、skip 与基线一致）；`flutter analyze --fatal-infos --fatal-warnings` 保持 0；`git diff --check` 干净。备注：按基线环境 `LD_LIBRARY_PATH=$PWD/build/test-native/lib fvm flutter test --no-pub --concurrency=4` → 5800 通过 / 0 失败 / 150 skip（06:34）；首次未带 LD_LIBRARY_PATH 的失败均为 `libzip_flutter.so` 缺失等环境问题，已复跑排除。`fvm flutter analyze --fatal-infos --fatal-warnings` → No issues found；`git diff --check` 干净；`pubspec.lock` 未改。
- [x] 3.2 在 Linux 构建上实机确认：左上角无菜单按钮、顶栏布局正常、关键操作（设置/导航/侧栏/全屏/返回）可达；记录命令与结果。备注：`fvm flutter build linux --debug --no-pub` 成功；隔离 XDG 目录、`DISPLAY=:1` 启动，截图 `/tmp/s2-titlebar.png`（不入库）确认标题栏仅剩书架开关/Back/侧栏开关/标签/窗口按钮，无内联菜单；侧栏可见 Home/Favorites/Explore/Categories/Settings，Back 与侧栏开关正常。全屏由 F11 承载，已由新增测试验证 `setFullScreen`；会话内未手动触发（无输入注入工具），Windows/Linux 实机验收仍归 owner。
- [x] 3.3 编写 delivery.md：对照表、改动文件、测试计数、Linux 实机结果、macOS 未受影响说明。备注：`openspec/changes/s2-remove-nonmac-inline-menu/delivery.md` 已写，含 §1 对照表、§2 改动文件、§3 测试与自检、§4 Linux 实机、§5 macOS 未受影响与局限。

## Workflow follow-up

- owner 在 Windows/Linux 实机验收顶栏；验收通过后归档并将 `shell/inline-menu-portability` 合入正式 specs。
