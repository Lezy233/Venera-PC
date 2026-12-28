# Spec Delta

## REMOVED Requirements

### Requirement: 侧栏头部导航控件与 macOS 原生红绿灯定位

**Reason**: macOS 侧边标签栏形态改用 Flutter 自绘扁平红绿灯作为唯一可见外观；AppKit 异步位移原生按钮会在侧栏折叠/展开首帧产生可见定位延迟与位移，owner 2026-12-27/28 要求手绘扁平样式，并通过透明原生命中层触发系统原生窗口管理悬停菜单。

**Migration**: 由下方「侧栏头部导航控件与 macOS 侧栏自绘红绿灯定位」「macOS 侧栏红绿灯原生悬停菜单与显隐」取代；原生红绿灯仅在顶部标签栏形态以可见外观保留系统默认位置。

## ADDED Requirements

### Requirement: 侧栏头部导航控件与 macOS 侧栏自绘红绿灯定位

`DesktopWorkspaceNavControls` 的侧栏开关、后退、前进、刷新 MUST 使用统一命中区 40×36、18px 图标与同一垂直中心线。macOS 侧边标签栏形态下，`DesktopSidebarHeader` MUST 以 Flutter 自绘三枚扁平实色圆点作为红绿灯唯一可见外观（关闭 `#FF5F57`、最小化 `#FEBC2E`、缩放 `#28C840`，直径 12、间隙 8、无渐变/描边/阴影，登记设计例外 E-20）；圆点组距面板上/左各 12，与导航控件同中心线（窗口内容坐标中心 `(26, 26)`、`(46, 26)`、`(66, 26)`），导航控件从面板内 80 起。圆点 MUST 位于头部 widget 树内随面板同帧移动，MUST NOT 出现可见的异步位移；原生标准按钮 MUST NOT 以可见外观出现。

#### Scenario: macOS 侧栏头部自绘红绿灯首帧定位

- **WHEN** macOS 用户在侧边标签栏形态展开侧栏或悬停预览
- **THEN** 三枚扁平实色圆点从首帧即位于面板内距上缘/左缘各 12、与侧栏开关/后退/前进/刷新同中心线，并随侧栏滑动无可见跳变

### Requirement: macOS 侧栏红绿灯原生悬停菜单与显隐

macOS 侧边标签栏形态下，侧栏头部可见（展开、悬停预览、紧凑覆盖）时，原生标准按钮 MUST 以近零透明度的可命中层分别叠放在三枚圆点中心；指针悬停 MUST 触发系统原生窗口管理菜单（如 Move & Resize / Fill & Arrange / Full Screen / Move to …），点击 MUST 走原生窗口动作；MUST NOT 用普通 Tooltip 气泡替代原生菜单，MUST 保留 `Semantics` 标签与 Flutter 点击兜底。折叠胶囊与沉浸阅读时原生层 MUST 隐藏并清除叠放；顶部标签栏形态恢复原生默认位置与可见外观。

#### Scenario: 悬停原生菜单与窗口动作

- **WHEN** 指针移到绿色圆点上
- **THEN** 出现 AppKit 原生窗口管理菜单（Move & Resize / Fill & Arrange / Full Screen 等），不出现普通文字 Tooltip 气泡；点击三枚圆点执行原生关闭/最小化/缩放窗口行为

#### Scenario: 折叠隐藏与还原

- **WHEN** 侧栏折叠、进入沉浸阅读或切回顶部标签栏形态
- **THEN** 折叠胶囊与沉浸态不显示圆点且原生层隐藏；切回顶部标签栏形态时原生红绿灯恢复默认位置与可见外观

### Requirement: macOS 侧栏红绿灯悬停视觉反馈

macOS 侧边标签栏形态下，指针进入任一自绘圆点命中区时 MUST 以 `AppMotion.fast` 级动画呈现悬停反馈：三枚圆点颜色向 `ColorScheme.scrim` 变暗并淡入对应图标（关闭 ×、最小化 −、最大化 ⤢）；指针离开、侧栏隐藏或切回顶部形态时 MUST 在动画内复位。悬停状态 MUST 由原生透明命中层的指针进入/离开经通道回传（`trafficLightsHover`），图标与变暗色 MUST 走主题语义色且不新增硬编码颜色。

#### Scenario: 悬停变暗与图标淡入

- **WHEN** 指针移到三枚圆点中的任意一枚上
- **THEN** 三枚圆点在 ~160ms 内变暗并在中心淡入关闭/最小化/最大化图标；指针离开后恢复原色且图标淡出；不显示普通 Tooltip 气泡

#### Scenario: 隐藏或切换时复位

- **WHEN** 指针悬停期间侧栏折叠、进入沉浸阅读或切回顶部标签栏形态
- **THEN** 悬停状态立即清除、图标隐藏且不再跟踪指针
