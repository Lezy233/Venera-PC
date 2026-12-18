# design-system/tokens Specification

## Purpose
设计 token 与断点系统：项目唯一的视觉与布局常量来源，所有界面的颜色、字体、圆角、间距、阴影、动效与响应式断点取值必须来自本系统，杜绝散落硬编码。

## Requirements

### Requirement: 单一 token 来源

所有界面代码 MUST 从设计 token 系统读取颜色、字体、圆角、间距、阴影与动效时长，MUST NOT 引入新的散落硬编码值；个别确有理由的偏离 MUST 在代码注释中说明并记入 design-spec.md 的例外清单。

#### Scenario: 新增页面

- **WHEN** 任何执行 agent 新增一个页面或组件
- **THEN** 其中的间距、圆角、字号取值全部来自 token 常量，flutter analyze 无新增告警

#### Scenario: 审查例外

- **WHEN** 维护者审查 diff 时发现未走 token 的字面量
- **THEN** 能在一处文档（design-spec.md 例外清单）查到该偏离是否已被记录

### Requirement: 统一断点系统

响应式布局切换 MUST 只使用断点系统定义的常量（紧凑 / 中等 / 展开三档），MUST NOT 出现 720、900 等散落的自定义阈值。

#### Scenario: 设置页与导航栏一致

- **WHEN** 窗口宽度变化触发布局切换
- **THEN** 设置双栏、导航栏形态、命令中心可见性在相同宽度处切换

### Requirement: 间距尺度

界面间距 MUST 使用 4px 基底的间距尺度（4/8/12/16/24/32），off-scale 值必须有记录的理由。

#### Scenario: 审查新 UI

- **WHEN** 审查任何新界面
- **THEN** 所有 padding/margin/gap 均为尺度上的值或例外清单成员

### Requirement: 超椭圆圆角形状

所有可见圆角容器、按钮、菜单、面板、卡片、输入框容器与选中块 MUST 通过 `RoundedSuperellipseBorder`（`lib/design_system/shapes.dart` 的辅助 `appSuperellipse` / `appPill` / `AppShapes.*` / `appSurface` / `appClipRRect` / `appShapeClipper`）表达连续超椭圆圆角；MUST NOT 继续使用 `RoundedRectangleBorder` 或 `BoxDecoration(borderRadius:)` 绘制圆弧圆角；`AppRadius.*` 的数值取值保持不变，只更换形状表达。不可迁移项（`InputDecoration` 的 `InputBorder`、第三方包类型锁定的 `BoxDecoration` 参数、无圆角的单边边框）MUST 登记到 design-spec.md 例外清单。

#### Scenario: 新组件使用超椭圆

- **WHEN** 新增一个带圆角的面板、按钮或选中块
- **THEN** 其形状为 `RoundedSuperellipseBorder`，半径来自 `AppRadius.*`

#### Scenario: 迁移后无圆弧残留

- **WHEN** 扫描 `lib/` 中可见圆角的 `BorderRadius.circular` / `RoundedRectangleBorder` 用法
- **THEN** 仅剩例外清单列出的输入框边框、第三方锁定参数与无圆角边框

### Requirement: 设置与壳层新增布局 token

设置页与桌面壳层的新增布局与颜色取值 MUST 来自 `lib/design_system/tokens.dart`：`AppSizes.settingsContentMaxWidth = 800`、`settingsControlColumnWidth = 260`、`settingsRowMinHeight = 48`、`settingsRowStackWidth = 480`、`settingsPanelWidth = 640`、`detailsContentMaxWidth = 960`、`floatingNavHeight = 36`；颜色角色 `AppColorRoles.contentSurfaceHigh`（映射 `surfaceContainerHigh`，折叠侧栏悬浮导航胶囊底色）；侧栏选中底色使用 `accentContainer` 叠加 `AppOpacity.selectedContainer`（0.36）。`settingsSelectedIndicatorWidth` 标记废弃，不再用于选中态。

#### Scenario: 设置行与面板取值

- **WHEN** 实现设置行、搜索、浮动面板或折叠悬浮导航组
- **THEN** 宽度/高度/间距/颜色全部来自上述 token，不出现新的散落字面量

#### Scenario: 例外可查

- **WHEN** 审查发现 off-scale 圆角字面量仍存在
- **THEN** 能在 design-spec.md 例外清单查到对应条目（E-05/E-07/E-13/E-14 等）
