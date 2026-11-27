# Spec Delta

## Purpose

规定 macOS 退出应用快捷键：⌘Q 可用、与菜单一致、输入保护正确，并保证其他平台行为不变。

## ADDED Requirements

### Requirement: macOS 提供 ⌘Q 退出应用

macOS 构建 SHALL 支持 ⌘Q 退出应用，与现有「Quit Venera-PC」菜单项使用同一退出路径（`windowManager.close()`），不得出现系统菜单与 Flutter 菜单两个互相冲突的退出入口。

#### Scenario: 按下 ⌘Q 退出

- **WHEN** macOS 用户按下 ⌘Q，且没有焦点输入框或快捷键捕获
- **THEN** 应用按既有窗口关闭流程退出

#### Scenario: 菜单显示并触发同一动作

- **WHEN** 用户展开 macOS 应用菜单
- **THEN**「Quit Venera-PC」显示 ⌘Q 加速键
- **AND** 点击该菜单项与按下 ⌘Q 走同一关闭流程

### Requirement: 不干扰输入与其他平台

输入框获得焦点或正在捕获快捷键时，⌘Q MUST NOT 触发退出；Windows 与 Linux 的现有菜单与快捷键 MUST NOT 因本 change 改变。

#### Scenario: 输入中按 ⌘Q 不退出

- **WHEN** 文本输入框聚焦或快捷键捕获界面打开时按下 ⌘Q
- **THEN** 应用不退出，按键按正常输入/捕获语义处理

#### Scenario: 其他平台不受影响

- **WHEN** 在 Windows 或 Linux 上运行应用
- **THEN** 菜单与快捷键行为与本 change 前一致
