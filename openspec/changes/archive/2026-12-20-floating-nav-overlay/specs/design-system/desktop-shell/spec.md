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

### Requirement: 侧栏头部导航控件与 macOS 原生红绿灯定位

`DesktopWorkspaceNavControls` 的侧栏开关、后退、前进 MUST 使用统一命中区 40×36、18px 图标与同一垂直中心线。macOS 侧边标签栏形态 MUST 使用原生 `NSWindow` 标准窗口按钮（保留系统绿钮悬停菜单与原生外观），由 AppKit 整体位移标准按钮使关闭按钮中心落在窗口内容左上 `(26, 26)`（面板内嵌 8 + 距面板上/左 12 + 半径 6），三灯 MUST 保留系统当前原生相对间距（不人为改写；macOS 27 实测原生水平中心间距 23pt，旧版约 20pt）；悬浮面板四面 8 内嵌，头部 slot 仍让导航控件从面板内 80 起；胶囊形态隐藏。

#### Scenario: macOS 侧栏头部原生红绿灯等比内嵌

- **WHEN** macOS 用户在侧边标签栏形态展开侧栏或悬停预览
- **THEN** 三颗原生标准按钮可见，距侧栏面板上缘和左缘均为 12，与侧栏开关/后退/前进同一水平中心线；绿色按钮悬停出现系统窗口菜单

#### Scenario: 折叠隐藏与还原

- **WHEN** 侧栏折叠且无预览或切回顶部标签栏形态
- **THEN** 胶囊形态隐藏原生红绿灯；顶部形态恢复原生默认位置并显示，不保留自定义圆点
