# design-system/desktop-shell Specification

## Purpose
桌面外壳规范：窗口框架、顶栏、命令中心、侧栏的布局、密度与交互规则，浅色极简语言在壳层的唯一定义来源（阅读器全屏场景同样跟随本规范的主题规则，不设例外）。

## Requirements

### Requirement: 外壳结构一致

桌面端窗口 MUST 由统一的外壳组件构成（自定义标题栏 + 顶栏 + 导航侧栏 + 内容区），各页面 MUST NOT 自行实现第二套窗口级框架。桌面侧栏 MUST 以悬浮面板呈现：整体内嵌 `AppSpacing.sm`、圆角 `AppRadius.lg`、1px `shellBorder`、`contentSurfaceRaised` 底色，悬停预览与紧凑覆盖层加 `AppShadows.floating`；子组件不得再铺不透明底色或自画分隔线覆盖该面板。侧边标签栏模式下的 macOS 与 Linux 是既有外壳的平台适配例外：隐藏独立顶栏并把后退/前进/侧栏开关收进侧边栏顶部（见 `workspace/vertical-tabs`）；Windows 保持上述结构。

#### Scenario: 任意页面

- **WHEN** 用户在桌面端浏览任意页面
- **THEN** 窗口控件、顶栏、导航的位置与行为一致，无页面私造的标题栏

#### Scenario: 侧边模式的平台例外

- **WHEN** 用户在 macOS 或 Linux 上把标签栏位置设为侧边
- **THEN** 独立顶栏隐藏，侧边栏顶部承载后退、前进与侧栏开关，且没有页面另造窗口级框架

#### Scenario: 侧栏悬浮面板

- **WHEN** 用户展开侧栏、打开紧凑覆盖层或触发悬停预览
- **THEN** 侧栏以带内嵌留白、圆角 12、1px 描边与 `contentSurfaceRaised` 底色的悬浮面板呈现，展开时面板右缘与内容左缘留有 8px 空隙

### Requirement: 命令中心行为

顶栏搜索框（命令中心）MUST 显示与当前上下文匹配的提示语（已实现：全局搜索/搜索收藏/搜索章节），且在窗口宽度低于展开断点时隐藏。

#### Scenario: 上下文切换

- **WHEN** 用户从收藏页切换到阅读器
- **THEN** 命令中心提示语随之变化，无需用户猜测当前搜索目标

### Requirement: 侧栏控件状态可见

侧栏开关按钮在不可用页面 MUST 显示为禁用态而不是消失，且禁用时有 tooltip 说明原因。

#### Scenario: 非收藏页

- **WHEN** 用户在非收藏页查看顶栏侧栏开关
- **THEN** 按钮可见但置灰，tooltip 说明"仅收藏页可用"

### Requirement: 装饰克制

壳层 MUST NOT 使用移动端装饰（如列表选中项尾随箭头图标）；强调色使用遵循 token 系统。侧栏标签、设置分类与收藏分组的选中/悬停态 MUST 为内嵌圆角块（水平 `AppSpacing.sm` 外边距、`AppRadius.md`、选中 `accentContainer` 叠加 `AppOpacity.selectedContainer`、非选中悬停叠加 `AppOpacity.hover`，键盘焦点用圆角 accent 描边），MUST NOT 使用贴满整行的直角色块或左侧 2px 色条；所有可见圆角 MUST 采用超椭圆形状（见 `design-system/tokens`）。

#### Scenario: 设置分类选中态

- **WHEN** 用户在桌面端选中一个设置分类
- **THEN** 选中项显示为内嵌圆角块（无左侧色条、无尾随箭头），悬停其它分类时出现 hover 叠加

#### Scenario: 侧栏标签与收藏分组选中态

- **WHEN** 用户在纵向标签列表选中标签或在收藏侧栏选中分组
- **THEN** 选中项同样显示为内嵌圆角块，三处底色透明度一致（0.36）

### Requirement: Linux 窗口不携带客户端装饰缩放边

Linux 桌面外壳 MUST NOT 挂载 GTK 标题栏或客户端装饰（CSD）缩放边距：窗口 MUST 以自绘 Flutter 外壳呈现无边框内容，GTK 层 MUST 使用 `gtk_window_set_title` 而非 `gtk_window_set_titlebar`/GtkHeaderBar，并保持 `gtk_window_set_decorated(window, FALSE)`。应用自身的 `VirtualWindowFrame` MUST NOT 使用 `DragToResizeArea` 或任何边缘缩放手柄（`windowManager.startResizing` 等），窗口四条边缘 MUST NOT 出现缩放光标。在 niri 等支持 window-initiated resize 的合成器下，拖拽窗口左右边缘 MUST NOT 改变窗口宽高；左边缘的侧栏悬停热区 MUST 完整落在应用内容上（不被缩放边占据）。窗口标题、窗口按钮与拖动区 MUST 保持既有行为；niri 自身 `Mod`+右键拖动的交互缩放不受影响。

#### Scenario: 应用内边缘无缩放手柄

- **WHEN** 用户把指针移到窗口边缘或按住左键拖动边缘（在应用窗口内容范围内）
- **THEN** 不出现缩放手柄或缩放光标，窗口尺寸不变，指针事件按内容区处理

#### Scenario: niri 拖窗口边缘不缩放

- **WHEN** 用户在 niri 下把指针移到窗口左/右边缘并按下拖动
- **THEN** 窗口宽高不变，不出现窗口缩放；指针事件仍按内容区处理

#### Scenario: 左边缘热区命中

- **WHEN** 侧栏收起且指针移到窗口左边缘 16px 热区内
- **THEN** 悬停预览按既有延迟显示，不被 GTK CSD 缩放边拦截

#### Scenario: 窗口标题与按钮不回退

- **WHEN** Linux 窗口显示在任务栏/切换器中或使用右上角窗口按钮
- **THEN** 窗口标题与最小化/最大化/关闭按钮行为与改动前一致

### Requirement: 无涟漪指针反馈与侧栏过渡

桌面指针交互 MUST NOT 播放 Material 触屏涟漪：`ThemeData.splashFactory` MUST 为 `NoSplash.splashFactory`，按下/hover 反馈使用 hover/pressed 叠加或明确底色切换。侧栏与导航形态的收起/展开 MUST 具备 250ms（`AppMotion.emphasized`）`easeOutCubic` 过渡，面板与内容偏移同步进行；拖拽 resize MUST 跟手、不加动画；`MediaQuery.disableAnimationsOf` 为真时过渡时长 MUST 归零。

#### Scenario: 桌面点击无涟漪

- **WHEN** 用户在桌面端点击按钮、列表行或标签
- **THEN** 不出现 Material 圆形涟漪，只有 hover/pressed 底色或叠加变化

#### Scenario: 侧栏收起有过渡

- **WHEN** 用户点击侧栏开关收起或展开侧栏
- **THEN** 侧栏面板与内容偏移在 250ms 内平滑过渡，不瞬移

#### Scenario: 减少动画立即完成

- **WHEN** 用户启用减少动画后切换侧栏
- **THEN** 状态立即更新，无残留动画层

### Requirement: 页面返回按钮去重

桌面壳层（工作区顶栏、侧栏顶部或折叠悬浮导航组）已提供前进/后退时，内容页面 MUST NOT 再渲染自身返回按钮；覆盖 `Appbar`/`SliverAppbar` 默认返回、设置左栏标题区、历史/本地/重排页头部返回与页面级搜索栏（`SliverSearchBar` / `AppSearchBar`）。返回按钮仅保留于 compact 单栏导航、模态页与独立窗口。判断统一使用 `shellProvidesPageBack(context)` / 壳层作用域信号，不得由页面各自硬编码。

#### Scenario: 工作区内页面无重复返回

- **WHEN** 桌面工作区内打开设置分类、历史、本地或重排页
- **THEN** 页面不出现自己的返回按钮，只保留壳层前进/后退

#### Scenario: 搜索页仅壳层返回

- **WHEN** 用户在桌面工作区打开搜索页或搜索结果页
- **THEN** 页面内不渲染第二个返回键，壳层返回可完成返回步骤

#### Scenario: 模态页保留返回

- **WHEN** 用户在浮动面板、弹窗或独立路由中查看带返回键的页面
- **THEN** 该页面仍显示自己的返回按钮并可返回

#### Scenario: 窄窗单栏保留返回

- **WHEN** 窗口处于 compact 单栏模式且壳层未提供前进/后退
- **THEN** 页面保留自身返回按钮

### Requirement: 折叠侧栏悬浮导航组

标签栏位置为「侧边」的 macOS/Linux 形态下，侧栏折叠或紧凑覆盖层关闭且无悬停预览、且不处于沉浸阅读时，侧栏开关／后退／前进／刷新 MUST 以悬浮胶囊 overlay 留在内容区左上角（外边距 `AppSpacing.sm`、宽 `AppSizes.floatingNavWidth`=168、高 `AppSizes.floatingNavHeight`=36、`AppRadius.pill`、`contentSurfaceHigh` 底色、1px `shellBorder`、`AppShadows.floating`，后退/前进禁用态使用 `disabledForeground` 且保持占位）。胶囊 MUST NOT 让内容整体增加顶部占位行；页面头部（`Appbar`/`SliverAppbar`/阅读器顶栏）在胶囊可见时 MUST 于 leading 侧让出 `AppSizes.floatingNavLeadingInset`（176），按水平重叠计算，胶囊隐藏时为 0。侧栏展开或预览可见时按钮回到侧栏头部，MUST NOT 同时存在两份。

#### Scenario: 折叠时胶囊可见

- **WHEN** 用户折叠侧边标签栏且没有悬停预览
- **THEN** 内容区左上角出现含侧栏开关/后退/前进/刷新的悬浮胶囊，页面头部与其共享同一水平行且左侧让出 176，不出现额外的顶部整行留白

#### Scenario: 展开后胶囊让位

- **WHEN** 用户点击胶囊中的侧栏开关或触发预览展开侧栏
- **THEN** 悬浮胶囊消失、页面头部左侧避让归零，同组四个按钮出现在侧栏头部且只有一份

#### Scenario: 沉浸阅读隐藏

- **WHEN** 用户进入沉浸阅读
- **THEN** 悬浮胶囊与头部避让都不显示

### Requirement: 菜单浮层表面

锚定菜单/下拉浮层 MUST 使用与页面可区分的浮起表面：圆角 `AppRadius.lg`、1px `contentBorder`、`contentSurfaceRaised` 底色、`AppShadows.floating`，选项高亮为内嵌圆角块（选中 `accentContainer` + 明确标记，hover/focus 叠加 `AppOpacity.hover`）；触发框 MUST 有圆角边框与明确底色。设置行 `Select` 与「当前方案」选择器（`SelectField`）共用同一浮层实现（`floating_menu.dart`）；不得使用与页面同色、无边框、整行直角高亮的菜单。

#### Scenario: 当前方案下拉

- **WHEN** 用户在设置阅读页打开「当前方案」下拉
- **THEN** 触发框显示圆角 1px 边框与底色；弹出菜单为圆角 12、带边框与浮起阴影，选中项为圆角高亮

#### Scenario: 设置行下拉一致

- **WHEN** 用户在设置行打开一个 4+ 选项的下拉
- **THEN** 菜单表面与高亮规则和「当前方案」一致

### Requirement: 宽屏详情内容居中限宽

详情页在内容视口宽度大于 960（`AppSizes.detailsContentMaxWidth`）时 MUST 将全部内容收进居中的 960 宽列；≤960 时保持全宽原布局；滚动视口保持整宽，不随内容缩窄。该居中内容列 MUST 同样适用于加载占位与错误态，MUST NOT 等加载完成后才切换为居中。

#### Scenario: 宽视口居中

- **WHEN** 用户在 1400 宽视口打开漫画详情页
- **THEN** 详情全部内容位于居中的 960 宽列内，左右留白对称，滚动视口仍占满宽度

#### Scenario: 加载态同样居中

- **WHEN** 用户在 1400 宽视口打开漫画详情且数据仍在加载
- **THEN** 加载占位位于同一居中的 960 宽列内，与加载完成后的内容列左右对齐，不出现满宽到居中的跳变

#### Scenario: 窄视口不变

- **WHEN** 用户在 700 宽视口打开漫画详情页
- **THEN** 详情内容保持全宽与原有内边距

### Requirement: 页面头部避让与顶栏拖窗

悬浮胶囊可见时，页面自己的顶栏 MUST 与胶囊共行：标题/筛选/右侧动作（如「更多」）在胶囊右侧起排，MUST NOT 因胶囊再被推到下一行。页面头部（`Appbar`/`SliverAppbar`/阅读器顶栏）的空白带与胶囊内非按钮区域 MUST 支持 `DragToMoveArea` 拖动窗口，按钮、可点击标题与输入控件 MUST 优先命中而不被拖拽区域吞掉。胶囊不可见时头部不增加额外缩进，窗口拖动行为与现状一致。

#### Scenario: 详情页顶栏与胶囊同一行

- **WHEN** 用户在折叠侧边栏后打开漫画详情页
- **THEN** 胶囊在左、详情页「更多」动作在同一行右侧，详情内容不被整条顶部留白下推

#### Scenario: 顶栏空白可拖窗

- **WHEN** 用户在页面顶栏空白处按下并拖动
- **THEN** 窗口开始移动；按在按钮或标题交互区时执行原控件动作，不触发拖窗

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
