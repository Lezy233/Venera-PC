# Delivery — S2 非 macOS 移除左上角内联菜单

## 1. 原菜单项 → 新入口对照表

`DesktopInlineMenuBar` 仅在非 macOS 的 `WindowFrame` 标题栏渲染，包含以下五组。逐项核对现有入口如下（「新入口」均为本次改动后仍然存在的入口）：

| 原菜单组 | 原菜单项 | 动作 | 非 macOS 新入口 | 状态 |
|---|---|---|---|---|
| File | Settings… | `chrome.openSettingsAction` | 收藏/书架侧栏底部 **Settings** 按钮（`side_bar.dart`）+ 全局快捷键 `Ctrl+,` | 已有 |
| File | Search… | `chrome.openSearchAction` | 顶栏 `DesktopSearchBox`（宽屏）+ 全局快捷键 `Ctrl+F` | 已有 |
| File | Close Window | `windowManager.close()` | 标题栏右侧关闭按钮（`_WindowButtons`）；系统窗口控件 | 已有 |
| View | Left sidebar | `toggleLeftSidebar` | 顶栏 `DesktopLayoutControls` 左侧栏开关 + 全局快捷键 `Ctrl+B` | 已有 |
| View | Right sidebar | `toggleRightSidebar` | 顶栏 `DesktopLayoutControls` 右侧栏开关 + 全局快捷键 `Ctrl+Shift+B` | 已有 |
| View | Full Screen | `toggleDesktopFullScreen` | **新增全局快捷键 `F11`（`app.toggleWindowFullscreen`）**；阅读器内仍为 `F12` + 底栏全屏按钮 | 本次补充 |
| Navigate | Home / Favorites / Explore / Categories | `chrome.navigateTo(0..3)` | 左侧导航栏四个入口 + 全局快捷键 `Ctrl+1–4` | 已有 |
| Navigate | Back | `chrome.goBack` | 顶栏 **Back** 按钮 + 全局快捷键 `Alt+←` | 已有 |
| Reader | Reading Settings / Chapter List / Thumbnails | `chrome.readerActions.*` | 阅读器内既有手势、底栏动作与缩略图栏 | 已有 |
| Help | About Venera-PC | `showDesktopAbout()` | 设置 → 关于（`features/settings/about.dart`） | 已有 |
| Help | GitHub Repository | `launchUrlString(...)` | 设置 → 关于页 GitHub 链接（`about.dart`） | 已有 |

唯一没有壳层入口的项是 **View → Full Screen**：原内联菜单是阅读器之外唯一的全屏入口。按 tasks 1.2 选择「快捷键」这一最小补充方式，新增 global 动作 `app.toggleWindowFullscreen`：

- 默认绑定 `F11`（仅非 macOS；`macOSBindings: []`，macOS 继续使用原生菜单的 Full Screen，菜单内容零改动）；
- 分发到既有 `toggleDesktopFullScreen()`，与 macOS 菜单项同一实现；
- 动作出现在 设置 → 键盘快捷键，可自定义/清除，且沿用现有冲突检测与输入框保护。

## 2. 改动文件

| 文件 | 改动 |
|---|---|
| `lib/components/window_frame.dart` | 删除标题栏的 `if (!App.isMacOS) const DesktopInlineMenuBar(),` 渲染 |
| `lib/components/desktop_top_bar.dart` | 删除 `DesktopInlineMenuBar`、`_InlineMenu`、`_InlineItem` 与不再使用的 `url_launcher` import；保留 `toggleDesktopFullScreen()` 与 `showDesktopAbout()` 供 macOS 菜单/新快捷键复用 |
| `lib/foundation/shortcuts/shortcut_registry.dart` | 新增 `ShortcutCommand.toggleWindowFullscreen` 与 global 动作 `app.toggleWindowFullscreen`（`F11`，非 macOS 默认；macOS 空绑定） |
| `lib/app_shell/global_shortcuts.dart` | `GlobalShortcutTarget` 新增 `toggleWindowFullscreen` 分支，调用 `toggleDesktopFullScreen()` |
| `assets/translation.json` | 删除仅内联菜单使用的 `"Application menu"` zh_CN/zh_TW；新增 `"Toggle window fullscreen"` zh_CN「切换窗口全屏」/ zh_TW「切換視窗全螢幕」 |
| `test/app_shell/keyboard_shortcuts_test.dart` | 新增「non-macOS title bar has no inline menu and F11 keeps fullscreen reachable」；既有 `DesktopApplicationMenuBar.menus` 断言全部保留 |
| `test/foundation/shortcuts/shortcut_registry_test.dart` | 动作计数 21→22、global 14→15；断言非 macOS `f11`、macOS 空绑定 |

未改：`lib/app_shell/desktop_menus.dart`（macOS `PlatformMenuBar` 内容）、`macos/` 下任何文件、数据层与既有快捷键默认值。

## 3. 测试与自检

| 命令 | 结果 |
|---|---|
| `fvm flutter test --no-pub test/app_shell/keyboard_shortcuts_test.dart test/foundation/shortcuts/shortcut_registry_test.dart` | 15 通过 / 0 失败 / 0 skip |
| `LD_LIBRARY_PATH=$PWD/build/test-native/lib fvm flutter test --no-pub --concurrency=4` | **5800 通过 / 0 失败 / 150 skip**，exit 0（06:34） |
| `(cd tool/code_audit && fvm dart pub get --enforce-lockfile)` + `fvm flutter analyze --fatal-infos --fatal-warnings` | `No issues found!`（0 项） |
| `git diff --check` | 干净 |

说明：

- 全量首次未带 `LD_LIBRARY_PATH` 时出现 `libzip_flutter.so` 缺失导致的 sync/network 原生库失败与 `PlatformException(create-failed)`，属环境库路径问题；按归档基线的环境变量（`build/test-native/lib`）复跑后 0 失败，与本次改动无关。
- 全量数比归档基线 5791 多 9 项：本 change 新增 1 项，另有基线记录之后进入 main 的测试及工作区中尚未提交的 S1 用例；skip 数维持 150 与基线一致。
- `pubspec.lock` 未改动（未执行 `pub upgrade/add`；构建与测试均 `--no-pub`）。

## 4. Linux 实机核对

命令（隔离数据目录，截图仅留 /tmp）：

```bash
export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897
fvm flutter build linux --debug --no-pub
cd build/linux/x64/debug/bundle
env DISPLAY=:1 GDK_BACKEND=x11 \
  XDG_DATA_HOME=/tmp/s2-gui/data XDG_CONFIG_HOME=/tmp/s2-gui/config \
  XDG_CACHE_HOME=/tmp/s2-gui/cache LD_LIBRARY_PATH=$PWD/lib \
  ./venera-pc
DISPLAY=:1 import -window root /tmp/s2-titlebar.png
```

结果（截图 `/tmp/s2-titlebar.png`，未入库）：

- 标题栏从左到右为：书架开关、Back、左右侧栏开关、标签栏、Debug、最小化/最大化/关闭；**左上角不再出现「文件 / 视图 / 导航 / 阅读器 / 帮助」内联菜单**，也未出现折叠态汉堡菜单。
- 左侧导航栏可见 Home / Favorites / Explore / Categories，底部可见 Settings；Back 按钮与侧栏开关同排，顶栏布局正常，无空洞或溢出。
- 设置可经侧栏底部按钮与 `Ctrl+,` 打开；导航可经侧栏与 `Ctrl+1–4`；侧栏可经顶栏开关与 `Ctrl+B`/`Ctrl+Shift+B`；关闭窗口经标题栏关闭按钮。全屏入口由 `F11` 提供，已由自动化用例验证经全局注册表调用 `setFullScreen`（本机无输入注入工具，未在截图会话中手动触发 F11）。
- 该显示为 fixture 虚拟显示（`:1`），截图证明 Linux 构建的标题栏结构与可达入口，不等同于 owner 桌面实机验收。

## 5. macOS 未受影响与局限

- macOS 仍使用 `DesktopApplicationMenuBar` 的 `PlatformMenuBar`；本次未修改其菜单项、快捷键或 xib。`keyboard_shortcuts_test` 中所有基于 `DesktopApplicationMenuBar.menus` 的断言保持通过。
- 新增动作在 macOS 默认无绑定，因此 macOS 菜单不显示新加速键，行为与改动前一致。
- 局限：Windows 构建未在本机运行（无 Windows 实机），需 owner 在 Windows/Linux 实机验收顶栏与 F11；F11 在截图会话中未手动触发。
