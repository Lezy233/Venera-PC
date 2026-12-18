# Spec Delta

## Purpose

对 `design-system/desktop-shell` 的增量修订：为侧边标签栏模式下的 macOS 与 Linux 明确顶栏可收进侧边栏的平台适配例外，Windows 与顶部标签栏模式保持原外壳结构。

## MODIFIED Requirements

### Requirement: 外壳结构一致

桌面端窗口 MUST 由统一的外壳组件构成（自定义标题栏 + 顶栏 + 导航侧栏 + 内容区），各页面 MUST NOT 自行实现第二套窗口级框架。侧边标签栏模式下的 macOS 与 Linux 是既有外壳的平台适配例外：隐藏独立顶栏并把后退/前进/侧栏开关收进侧边栏顶部（见 `workspace/vertical-tabs`）；Windows 保持上述结构。

#### Scenario: 任意页面

- **WHEN** 用户在桌面端浏览任意页面
- **THEN** 窗口控件、顶栏、导航的位置与行为一致，无页面私造的标题栏

#### Scenario: 侧边模式的平台例外

- **WHEN** 用户在 macOS 或 Linux 上把标签栏位置设为侧边
- **THEN** 独立顶栏隐藏，侧边栏顶部承载后退、前进与侧栏开关，且没有页面另造窗口级框架
