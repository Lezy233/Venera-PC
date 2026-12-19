# Spec Delta

## Purpose

对 `design-system/desktop-shell` 的增量修订：折叠悬浮导航组改为 overlay 与页面头部共行（不再预留 52 顶部整行），页面头部左侧避让并可拖窗，侧栏头部导航控件统一并与 macOS 红绿灯对齐。

## MODIFIED Requirements

### Requirement: 折叠侧栏悬浮导航组

标签栏位置为「侧边」的 macOS/Linux 形态下，侧栏折叠或紧凑覆盖层关闭且无悬停预览、且不处于沉浸阅读时，侧栏开关/后退/前进 MUST 以悬浮胶囊 overlay 留在内容区左上角（外边距 `AppSpacing.sm`、宽 `AppSizes.floatingNavWidth`=128、高 `AppSizes.floatingNavHeight`=36、`AppRadius.pill`、`contentSurfaceHigh` 底色、1px `shellBorder`、`AppShadows.floating`，后退/前进禁用态使用 `disabledForeground` 且保持占位）。胶囊 MUST NOT 让内容整体增加顶部占位行；页面头部（`Appbar`/`SliverAppbar`/阅读器顶栏）在胶囊可见时 MUST 于 leading 侧让出 `AppSizes.floatingNavLeadingInset`（136），胶囊隐藏时为 0。侧栏展开或预览可见时按钮回到侧栏头部，MUST NOT 同时存在两份。

#### Scenario: 折叠时胶囊可见

- **WHEN** 用户折叠侧边标签栏且没有悬停预览
- **THEN** 内容区左上角出现含侧栏开关/后退/前进的悬浮胶囊，页面头部与其共享同一水平行且左侧让出 136，不出现额外的顶部整行留白

#### Scenario: 展开后胶囊让位

- **WHEN** 用户点击胶囊中的侧栏开关或触发预览展开侧栏
- **THEN** 悬浮胶囊消失、页面头部左侧避让归零，同组按钮出现在侧栏头部且只有一份

#### Scenario: 沉浸阅读隐藏

- **WHEN** 用户进入沉浸阅读
- **THEN** 悬浮胶囊与头部避让都不显示

## ADDED Requirements

### Requirement: 页面头部避让与顶栏拖窗

悬浮胶囊可见时，页面自己的顶栏 MUST 与胶囊共行：标题/筛选/右侧动作（如「更多」）在胶囊右侧起排，MUST NOT 因胶囊再被推到下一行。页面头部（`Appbar`/`SliverAppbar`/阅读器顶栏）的空白带与胶囊内非按钮区域 MUST 支持 `DragToMoveArea` 拖动窗口，按钮、可点击标题与输入控件 MUST 优先命中而不被拖拽区域吞掉。胶囊不可见时头部不增加额外缩进，窗口拖动行为与现状一致。

#### Scenario: 详情页顶栏与胶囊同一行

- **WHEN** 用户在折叠侧边栏后打开漫画详情页
- **THEN** 胶囊在左、详情页「更多」动作在同一行右侧，详情内容不被整条顶部留白下推

#### Scenario: 顶栏空白可拖窗

- **WHEN** 用户在页面顶栏空白处按下并拖动
- **THEN** 窗口开始移动；按在按钮或标题交互区时执行原控件动作，不触发拖窗

### Requirement: 侧栏头部导航控件与 macOS 自绘红绿灯几何

`DesktopWorkspaceNavControls` 的侧栏开关、后退、前进 MUST 使用统一命中区 40×36、18px 图标与同一垂直中心线。macOS 侧边标签栏形态下原生红绿灯 MUST 隐藏，由 `DesktopSidebarHeader` 自绘三枚扁平单色实心圆（红/黄/绿，直径 `AppSizes.trafficLightSize`=12、间距 `trafficLightSpacing`=8，无渐变/边框/高光）。侧栏悬浮面板 MUST 恢复四面 `AppSpacing.sm`=8 内嵌；圆点距面板上缘与左缘 MUST 同为 12，并与导航控件同水平中心线；悬浮胶囊形态不显红绿灯。

#### Scenario: macOS 侧栏头部红绿灯等比内嵌

- **WHEN** macOS 用户在侧边标签栏形态展开侧栏或悬停预览
- **THEN** 原生红绿灯隐藏，侧栏头部内显示三枚扁平单色圆点，距侧栏面板上缘和左缘均为 12，与侧栏开关/后退/前进同一水平中心线

#### Scenario: 折叠隐藏后还原

- **WHEN** 侧栏折叠且无预览
- **THEN** 侧栏头部与自绘红绿灯隐藏、原生红绿灯保持隐藏，胶囊内三个控件保持同一尺寸与中心线

### Requirement: macOS 自绘红绿灯窗口动作

三枚圆点 MUST 分别触发窗口关闭、最小化、缩放切换；关闭 MUST 走应用关闭守卫（与菜单 Quit 同一路径）。切回顶部标签栏形态时 MUST 恢复原生红绿灯显示且不渲染自绘圆点。

#### Scenario: 点击圆点执行窗口动作

- **WHEN** 用户点击红/黄/绿圆点
- **THEN** 分别触发关闭/最小化/缩放切换，不触发导航按钮或拖窗

#### Scenario: 回到顶部标签栏形态

- **WHEN** 用户把标签栏位置切回「顶部」
- **THEN** 原生红绿灯恢复显示、侧栏自绘圆点不再渲染
