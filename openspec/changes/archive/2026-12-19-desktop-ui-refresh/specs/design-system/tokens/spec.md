# Spec Delta

## Purpose

对 `design-system/tokens` 的增量修订：引入超椭圆圆角形状规则与设置/壳层新增布局 token。

## ADDED Requirements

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
