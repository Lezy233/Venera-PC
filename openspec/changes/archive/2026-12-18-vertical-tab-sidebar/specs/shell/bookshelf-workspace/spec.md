# Spec Delta

## Purpose

对 `shell/bookshelf-workspace` 的增量修订：侧边标签栏模式下 macOS 与 Linux 的顶栏控件并入侧边栏顶部，Windows 与顶部标签栏模式保持工作区顶栏。

## MODIFIED Requirements

### Requirement: A 书架型桌面壳层

桌面 medium/expanded SHALL 使用可收起的左侧书架导航与右侧工作区，工作区顶栏 SHALL 承载当前位置的搜索、历史与标签。macOS 交通灯右侧 SHALL 提供侧栏开关，页面 MUST NOT 自造第二套窗口框架或引入分屏。侧边标签栏模式下 macOS 与 Linux 的顶栏控件并入侧边栏顶部，Windows 保持上述顶栏。

#### Scenario: 收起侧栏保留工作现场

- **WHEN** 用户在收藏或搜索中已滚动并选择漫画后收起侧栏
- **THEN** 右侧工作区扩展，当前内容、选择和滚动位置保持，侧栏入口仍可使用

#### Scenario: 顶栏归属右侧工作区

- **WHEN** 用户展开或收起左侧导航
- **THEN** 搜索、历史与标签随右侧工作区调整，不横跨或遮挡左侧导航

#### Scenario: 侧边模式的顶栏归属

- **WHEN** 用户在 macOS 或 Linux 上把标签栏位置设为侧边
- **THEN** 独立顶栏不再渲染，后退、前进与侧栏开关位于侧边栏顶部，收起侧栏且无预览时一并隐藏
