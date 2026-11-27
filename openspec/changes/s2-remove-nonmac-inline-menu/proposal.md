# Proposal

## Why

owner 反馈 Windows/Linux 构建左上角出现「文件」「视图」「导航」等一排内联菜单按钮（`DesktopInlineMenuBar`），与 A 书架型合并顶栏的设计相冲突，占用顶栏空间。macOS 使用系统应用菜单，不受影响。移除后需要保证原本只在菜单里提供的操作仍有可达入口。

## What Changes

- Windows/Linux 的窗口框架不再渲染 `DesktopInlineMenuBar`（左上角「文件」「视图」「导航」「阅读器」「帮助」内联菜单）。
- 移除前逐项核对原有菜单项的可达性：设置、搜索、关闭窗口、全屏、侧栏开关、四个导航入口、返回、关于、GitHub 仓库。
- 对没有其他入口的项，补一个最小且符合壳层契约的入口（优先复用现有侧栏/顶栏控件、设置页与快捷键），不新建第二套菜单或工具栏；若某项确属 macOS 系统菜单专属（如关于应用），在非 macOS 删除而不迁移。
- macOS 原生菜单保持不变。
- 更新受影响的快捷键测试（`keyboard_shortcuts_test` 中依赖 `DesktopApplicationMenuBar.menus` 的断言）与任何引用内联菜单的 widget 测试。

## Capabilities

### New Capabilities

- `shell/inline-menu-portability`: 规定非 macOS 桌面壳层不显示内联应用菜单，以及原本菜单项在非 macOS 的可达入口。

### Modified Capabilities

无；`shell/bookshelf-workspace` 的合并顶栏结构不变，只是去掉一层菜单按钮。

## Impact

- 影响 `lib/components/desktop_top_bar.dart`（`DesktopInlineMenuBar` 及其测试种子）、`lib/components/window_frame.dart:437` 的渲染条件、可能影响导航/设置入口组件与 `test/app_shell/` 相关测试。
- 可能影响 `.tl` 与 `assets/translation.json`（若移除的菜单项文案不再使用）。
- 不改 macOS 菜单、快捷键默认值或数据层。

## Out of Scope

- 不重做左侧导航、侧栏或顶栏整体布局；只移除内联菜单并补可达入口。
- 不为非 macOS 新建等价的自绘菜单栏。
- 不改动 macOS 的 `PlatformMenuBar` 菜单内容。
