# shell/inline-menu-portability Specification

## Purpose

规定非 macOS 桌面壳层不渲染内联应用菜单，同时保证原菜单提供的操作在非 macOS 仍有可达入口且不引入新的菜单框架。

## Requirements

### Requirement: 非 macOS 不显示内联应用菜单

Windows 与 Linux 的窗口框架 MUST NOT 渲染「文件」「视图」「导航」「阅读器」「帮助」等内联菜单；macOS 原生应用菜单 MUST 保持不变。

#### Scenario: Windows/Linux 顶栏无菜单按钮

- **WHEN** 在 Windows 或 Linux 上启动应用
- **THEN** 窗口左上角不出现内联菜单按钮
- **AND** 顶栏其余元素（窗口控制、侧栏开关、历史、标签）布局正常

#### Scenario: macOS 菜单不受影响

- **WHEN** 在 macOS 上启动应用
- **THEN** 系统应用菜单与改动前一致

### Requirement: 移除的菜单项仍有可达入口

原内联菜单中的操作 MUST 在非 macOS 至少保有一个可达入口（现有侧栏/顶栏控件、设置页或快捷键），或者明确属于 macOS 专属并从非 macOS 移除；MUST NOT 因此在非 macOS 留下无法访问的功能。

#### Scenario: 关键操作可达

- **WHEN** 非 macOS 用户需要打开设置、进入首页/收藏/探索/分类、返回、关闭窗口或切换侧栏/全屏
- **THEN** 这些操作都能通过 UI 控件或快捷键完成
- **AND** 交付说明列出每项的原菜单项与新入口

#### Scenario: 删除后无残留渲染

- **WHEN** 代码中不再渲染内联菜单
- **THEN** 不存在对已删除菜单组件的引用
- **AND** 相关测试更新后全量通过
