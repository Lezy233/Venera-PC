# Venera-PC 设计契约（design-spec）

- 版本：v0.18（2026-12-28：morph 验收修订——圆角按胶囊半高 18→12 插值（禁止 999 直接插值产生椭圆期）、四键置于面板超椭圆裁切层之外不被边框遮盖、扩展锚点锁定原悬浮胶囊；前序 v0.17 连续 morph 与四键飞位）
- 状态：生效中。本文件是 Venera-PC 全部 UI 的唯一设计契约。
- 代码 token：`lib/design_system/tokens.dart`、`lib/design_system/breakpoints.dart`
- 维护规则：任何 UI 相关 change 的 proposal/design MUST 引用本文件对应章节；实现与本文件冲突时 MUST 先更新本文件再实现。代码中确有理由偏离契约的个案 MUST 登记到文末「例外清单」，否则视为违规。

## 1. 方向与意象

**现代极简（modern-minimal）**：中性底、排版主导、层级靠字重与留白、克制圆角与强调色。参考气质：Linear / Vercel / Notion，而不是 VSCode 的深色 tech-editor。

- 圆角是默认而非例外（2026-12-18 owner 确认放弃「锐利网格」）：控件默认 `AppRadius.md`（8），面板/卡片 `AppRadius.lg`（12），紧凑标签 `AppRadius.sm`（4）。共享组件的默认圆角 MUST 为 `AppRadius.md` 或其派生值，不得以 `BorderRadius.zero` 作为默认。
- 圆角形状是**超椭圆（continuous corners）**（2026-12-19 owner 确认）：所有可见圆角容器/按钮/菜单/面板/选中块 MUST 通过 `RoundedSuperellipseBorder`（`lib/design_system/shapes.dart` 的辅助）表达，不得继续用 `RoundedRectangleBorder` 或 `BoxDecoration(borderRadius:)` 绘制圆弧圆角；`AppRadius.*` 数值不变，只换形状。

**UX1 桌面结构（2026-11-07 owner 确认，2026-11-19 澄清）**：采用 A「书架型」——可收起的左侧导航 + 右侧工作区；以多标签和临时预览替代分屏。`explorations/ux1-directions` 的 A 草稿是布局、信息层级、控件组合与顶栏行数基线；生产实现使用本契约的 token、语义色、Material Icons 和真实业务内容，不逐像素照搬草稿的配色、封面、图标或 Web CSS 数值。侧栏、搜索、详情与阅读器共享本契约，不建立另一套视觉语言。

- 内容区与桌面壳层使用统一的浅色/深色语义语言；常规外壳与内容之间用 1px 分隔线建立层级，不靠深色色块、渐变或重阴影。**侧栏是唯一例外**：桌面侧栏为悬浮面板——整体内嵌留白（`AppSpacing.sm`）、圆角 `AppRadius.lg`、1px `shellBorder`、`contentSurfaceRaised` 底色，可加 `AppShadows.floating` 轻阴影，与内容区形成清楚分界（2026-12-19 owner 确认参考 Zen 侧栏）。
- 侧栏/列表的悬停态与选中态使用**内嵌圆角块**（水平 `AppSpacing.sm` 外边距、`AppRadius.md` 圆角、hover 为 `AppOpacity.hover` 叠加、选中为 `accentContainer`），不得用贴满整行的直角色块或整条左侧色条表达选中（2026-12-19 owner 确认）。
- 动态取色保留，但只作为**唯一强调色来源**：按钮、选中态、进度、焦点描边。大面积底色保持中性。
- **阅读器不设主题例外**：阅读器 chrome 跟随应用当前主题（浅色/深色），与全 App 一致；「画廊 / 暗室」的反差不作为设计目标。（2026-10-20 owner 修订：取消原沉浸深色例外。）
- UX1 起浅色与深色内容区都通过 `ColorScheme` 语义角色适配，不新增硬编码深色；不再把深色内容区推迟为独立视觉方向。

反模式（不允许）：

- 在浅色壳层里使用纯黑/纯白硬编码、VSCode 式深色色块、彩色渐变。
- 用阴影堆叠替代分隔线；卡片套卡片。
- 每个页面自造窗口级框架、标题栏或第二套导航。
- 用装饰性图标（如选中项尾随箭头）表达状态。

## 2. Token 表

Token 是唯一取值来源。颜色优先使用 `ColorScheme` 语义角色；需要表达「壳层 / 内容 / 强调 / 危险」语义时使用 `AppColorRoles` 别名。禁止 `Color(0xFF...)`、`Colors.black` 等硬编码（阅读器亦不设例外，跟随主题语义角色）。

### 2.1 间距（4px 基底）

| Token | 值 | 用途 |
|---|---|---|
| `AppSpacing.xs` | 4 | 图标与文字、紧密元素 |
| `AppSpacing.sm` | 8 | 控件内边距、列表项内间距 |
| `AppSpacing.md` | 12 | 分组内间距、紧凑容器 padding |
| `AppSpacing.lg` | 16 | 页面/区块标准 padding、栏间距 |
| `AppSpacing.xl` | 24 | 区块之间、设置页边距 |
| `AppSpacing.xxl` | 32 | 页面级大区块分隔 |

Off-scale 间距必须有理由并登记例外清单。组件自身的固定尺寸（高度/栏宽）不视为间距，使用 `AppSizes`。

### 2.2 圆角

| Token | 值 | 用途 |
|---|---|---|
| `AppRadius.sm` | 4 | 小标签、密集控件 |
| `AppRadius.md` | 8 | 标准控件、列表选中态、搜索框 |
| `AppRadius.lg` | 12 | 浮层、面板 |
| `AppRadius.pill` | 999 | 胶囊/圆形控件 |

### 2.3 动效

| Token | 值 | 用途 |
|---|---|---|
| `AppMotion.fast` | 160ms | hover、选中态、快速切换 |
| `AppMotion.normal` | 200ms | 常规内容切换 |
| `AppMotion.emphasized` | 250ms | 导航形态切换、较大的布局变化 |
| `AppMotion.slow` | 350ms | 大面积过渡 |
| `AppMotion.tooltipWait` | 600ms | tooltip 延迟 |

- 侧栏/导航形态的收起与展开 MUST 有过渡（时长 `AppMotion.emphasized`，250ms，曲线 easeOutCubic）；拖拽 resize 必须跟手，不加动画。固定侧栏/紧凑覆盖层/悬停预览 MUST 用同一 morph 层连续形变：面板表面矩形（`sm` 边距，宽 240→168、高 窗高−16→36）、半径 `AppRadius.lg`→胶囊半高（插值必须按裁剪后的实际半高 18 计算，MUST NOT 从 `AppRadius.pill`=999 直接数值插值）、底色 `contentSurfaceRaised`→`contentSurfaceHigh`、阴影边框保持；面板表面扩展起点严格锚定原悬浮胶囊左上角（左/上 `sm`=8）；完整内容前段淡出+裁切；过渡期间只保留一份四键，x 由表面内 80 滑到胶囊内 4（窗口 x 88→12），y 中心 26，四键与自绘红绿灯 MUST 渲染在面板超椭圆裁切层之外，不被形变圆角/边框遮罩；头部避让随胶囊显现进度 0→176 插值；macOS 自绘红绿灯前/后 30% 淡出淡化入、morph 期间隐藏原生命中层；中点可反向；终点与稳态几何零跳帧；悬停预览带指针滞回；减少动画零时长。
- 桌面指针交互 MUST NOT 播放 Material 触屏涟漪：`ThemeData.splashFactory` 为 `NoSplash.splashFactory`；按下/hover 反馈用 `AppOpacity.hover`（0.08）/`AppOpacity.pressed`（0.12）叠加或明确的底色切换。
- 系统或「减少动画」设置生效时，上述过渡时长归零。

### 2.4 阴影

| Token | 用途 |
|---|---|
| `AppShadows.floating(scheme, focused:)` | Linux 虚拟窗口外框等真正浮起的容器；颜色来自 `colorScheme.shadow` |
| 无 | 默认平面。壳层与内容之间用 1px `outlineVariant` 分隔，不用阴影 |

### 2.5 字体

| Token | 值 | 现有入口 |
|---|---|---|
| `AppFontSize.caption` | 10 | `ts.s10` |
| `AppFontSize.bodySmall` | 12 | `ts.s12` |
| `AppFontSize.body` | 14 | `ts.s14` |
| `AppFontSize.bodyLarge` | 16 | `ts.s16` |
| `AppFontSize.title` | 18 | `ts.s18` |
| `AppFontSize.titleLarge` | 20 | `ts.s20` |

字重层级：正文 regular；标题 `FontWeight.bold`（设置页、壳层标题）；辅助信息用 `colorScheme.onSurfaceVariant`，不缩小到 10px 以下。

### 2.6 透明度与颜色角色

| Token | 值 | 用途 |
|---|---|---|
| `AppOpacity.disabled` | 0.38 | 禁用态前景 |
| `AppOpacity.hover` | 0.08 | hover 叠加 |
| `AppOpacity.pressed` | 0.12 | 按下叠加 |
| `AppOpacity.selectedContainer` | 0.36 | 设置分类选中底色 |

| 角色 | 映射 | 用途 |
|---|---|---|
| `shellSurface` | `surface` | 标题栏、顶栏、导航栏底色 |
| `shellSurfaceHover` | `surfaceContainerHigh` | 壳层 hover、命令中心填充 |
| `shellBorder` | `outlineVariant` | 壳层 1px 分隔线 |
| `shellForeground` | `onSurface` | 壳层主文字/图标 |
| `shellForegroundMuted` | `onSurfaceVariant` | 壳层次要文字/图标、未选中态 |
| `disabledForeground` | `onSurface` @ 38% | 禁用态图标/文字 |
| `contentSurface` | `surface` | 内容区底色 |
| `contentSurfaceRaised` | `surfaceContainerLow` | 内容区轻量浮起容器 |
| `contentSurfaceHigh` | `surfaceContainerHigh` | 折叠侧栏悬浮导航胶囊底色 |
| `contentBorder` | `outlineVariant` | 内容区分隔线 |
| `accent` | `primary` | 强调色：选中、焦点、链接、主按钮 |
| `accentContainer` | `primaryContainer` | 选中底色 |
| `onAccentContainer` | `onPrimaryContainer` | 选中底色上的文字/图标 |
| `danger` | `error` | 危险操作（关闭按钮 hover、删除） |
| `onDanger` | `onError` | 危险底色上的图标 |

### 2.7 壳层组件尺寸

| Token | 值 | 说明 |
|---|---|---|
| `AppSizes.titleBarHeight` | 36 | 合并工作区顶栏高度（沿用既有 token 名） |
| `AppSizes.hairline` | 1 | 分隔线/描边宽度 |
| `AppSizes.windowControlWidth` | 46 | Windows/Linux 单个窗口按钮宽度 |
| `AppSizes.windowControlIconSize` | 10 | 窗口控件图形尺寸 |
| `AppSizes.shellIconSize` | 18 | 标题栏图标 |
| `AppSizes.shellControlSize` | 30 | 标题栏图标按钮点击区域 |
| `AppSizes.shellSearchIconSize` | 16 | 命令中心搜索图标 |
| `AppSizes.windowButtonsWidth` | 138 | 窗口按钮组总宽度 |
| `AppSizes.navTopBarHeight` | 48 | 移动形态顶栏 |
| `AppSizes.navBottomBarHeight` | 58 | 移动形态底栏 |
| `AppSizes.navSideRailWidth` | 48 | 桌面图标侧栏宽度 |
| `AppSizes.navItemSize` | 48 | 导航项点击区域 |
| `AppSizes.navBottomIndicatorWidth` | 64 | 移动底栏选中指示器宽度 |
| `AppSizes.navBottomIndicatorHeight` | 28 | 移动底栏选中指示器高度 |
| `AppSizes.navBottomIndicatorMinWidth` | 32 | 移动底栏未选中指示器宽度 |
| `AppSizes.navIconSize` | 24 | 导航图标 |
| `AppSizes.commandCenterWidth` | 320 | 命令中心搜索框宽度 |
| `AppSizes.commandCenterHeight` | 26 | 命令中心搜索框高度 |
| `AppSizes.settingsSidebarWidth` | 280 | 设置双栏左栏宽度 |
| `AppSizes.settingsCategoryHeight` | 46 | 设置分类行高 |
| `AppSizes.settingsHeaderHeight` | 56 | 设置左栏标题区高度 |
| `AppSizes.settingsSelectedIndicatorWidth` | 2 | 已废弃（侧栏选中改圆角块，无左侧色条）；保留常量待清理 |
| `AppSizes.authIconSize` | 36 | 认证页图标 |
| `AppSizes.floatingNavHeight` | 36 | 折叠侧栏悬浮导航胶囊高度 |
| `AppSizes.navControlWidth` | 40 | 侧栏头部/胶囊内导航控件统一命中宽度 |
| `AppSizes.floatingNavWidth` | 168 | 折叠侧栏悬浮导航胶囊宽度（4×navControlWidth + 2×xs） |
| `AppSizes.floatingNavLeadingInset` | 176 | 胶囊可见时页面头部左侧避让宽度（floatingNavWidth + sm） |

## 3. 断点

三档，采用 Material 3 窗口尺寸类数值：

| 档位 | 条件 | 布局含义 |
|---|---|---|
| compact | `width < 720` | 单栏；桌面书架侧栏按需覆盖内容，移动形态沿用顶栏 + 底栏；设置单页 |
| medium | `720 ≤ width < 1200` | 可收起书架侧栏 + 工作区；设置双栏；命令中心隐藏 |
| expanded | `width ≥ 1200` | 可收起书架侧栏 + 工作区；设置双栏；命令中心显示 |

- 统一入口：`Breakpoints.of(context)` / `Breakpoints.isCompact(context)` / `Breakpoints.isMedium(context)` / `Breakpoints.isExpanded(context)`。MUST NOT 在业务代码中出现 `720`、`900`、`1200` 等裸阈值。
- 同一宽度必须触发同一类切换：导航形态、设置双栏、命令中心可见性共享上述断点。
- 新旧对照（迁移记录）：旧侧栏切换 600 → 720；旧展开切换 1300 → 1200；设置双栏 720 → 720（含等号，`720` 起为双栏）；命令中心 900 → 1200（低于 expanded 隐藏）。
- 宽度恰好为 720 时属于 medium；恰好为 1200 时属于 expanded。

## 4. 容器策略

- 壳层：桌面 A 工作区采用合并的单行工作区顶栏 + 内容区。窗口控制／菜单、macOS 交通灯、侧栏开关、历史与多标签按草稿组合在同一工作区行，需要出现在工作区顶栏的搜索也归入该行；不得在其上再叠加独立标题栏。移动形态沿用顶栏（48）。桌面 medium/expanded 使用可收起书架侧栏 + 右侧工作区；侧栏是悬浮面板（内嵌 `AppSpacing.sm`、圆角 `AppRadius.lg`、1px `shellBorder`、`contentSurfaceRaised`、可选 `AppShadows.floating`），不参与内容滚动。compact 桌面侧栏手动打开时覆盖内容，Escape 或点击外部关闭；临时覆盖不得改写宽窗口侧栏偏好。
- 纵向标签侧栏（`side` 标签栏形态）：固定入口行（搜索/主页/收藏/发现/分类）置顶，不设独立「新建标签」行（每次点击固定入口即新建根页面标签）；普通标签行使用内嵌圆角块（左右 `AppSpacing.sm` 留白、`AppRadius.md`），删除贴边直角整行色块与行间直角分割线。左下角设置按钮 MUST 与顶部固定入口同方形图标按钮外观（无文字、统一命中区/图标/颜色/hover/focus、Tooltip、固定页打开时选中态）。
- 设置固定页：设置 MUST 是工作区级固定页面，由侧栏左下角设置按钮（及既有菜单/快捷键同语义入口）打开，**不得** push 进当前标签路由栈；打开时激活标签保持挂载与现场，标签标题/历史/工作区快照不变，标签列表不出现「设置」标签；点击标签/固定入口/工作区返回均返回原标签页面；再次点设置保持打开；旧记录的 settings 路由恢复时丢弃回退。
- 折叠侧栏悬浮导航组（2026-12-27 修订）：侧栏折叠或覆盖层关闭且无预览、非沉浸阅读时，侧栏开关／后退／前进／刷新以悬浮胶囊留在内容区左上角（`AppSpacing.sm` 外边距、宽 `floatingNavWidth`=168、高 `floatingNavHeight`=36、`AppRadius.pill`、`contentSurfaceHigh`、1px `shellBorder`、`AppShadows.floating`）。胶囊 MUST 作为 overlay 与页面头部共享同一水平行：MUST NOT 给内容整体加顶部占位行；页面头部（`Appbar`/`SliverAppbar`/阅读器顶栏等）在胶囊可见时 MUST 在 leading 侧让出 `floatingNavLeadingInset`（176），但避让 MUST 按水平重叠计算：页面头部左缘已位于胶囊右缘（176）右侧时（如设置/收藏左栏展开后的右侧内容栏）MUST 为 0，不得留空；头部左缘在胶囊区间内时才让出所需宽度（`floatingNavLeadingInset - 头部左偏移`，下限 0），胶囊消失时为 0；页面右侧动作（如「更多」）与胶囊同一行。页面头部空白带与胶囊内非按钮区域 MUST 可拖动窗口（`DragToMoveArea` 置于内容背景层，按钮/交互控件优先命中）。侧栏展开或预览可见时按钮回到侧栏头部，不得同时出现两份。
- 侧栏头部导航控件与 macOS 红绿灯（`DesktopWorkspaceNavControls` / `DesktopSidebarTrafficLights`）：侧栏开关/后退/前进/刷新 MUST 统一命中区 `navControlWidth`×36、图标 18px、同一垂直中心；刷新 `Icons.refresh`，无当前页面刷新处理器/刷新中禁用并保持占位。macOS 侧边标签栏形态采用「自绘可见圆点 + 原生近零 alpha 命中层」双层模型：可见外观 MUST 仅为 Flutter 自绘扁平红绿灯（关闭 `#FF5F57`、最小化 `#FEBC2E`、缩放 `#28C840`，纯色、无渐变/描边/阴影、悬停不改色，登记例外 E-20）；侧栏表面可见时（展开、紧凑覆盖、悬停预览），原生 `NSWindow` 标准按钮保持未隐藏、alpha 近零（`0.001`，肉眼不可见但可命中）叠放在三枚圆点精确中心，提供原生绿钮窗口管理悬停菜单（Move & Resize / Fill & Arrange / Full Screen / Move to …）与 AppKit 原生关闭/最小化/缩放窗口动作。原生按钮仅顶部标签栏形态以可见外观显示（`alpha=1`、默认 frame、`visible=true`）；侧栏折叠胶囊与沉浸阅读（`_sidebarSurfaceVisible` 为 false）原生隐藏（`isHidden=true`）且清空 overlay（恢复默认 frame 与 alpha 1）。侧栏悬浮面板四面 `AppSpacing.sm`=8 内嵌；`DesktopSidebarHeader`（Stateless）macOS 分支为 `Padding(left: trafficLightLeadingInset=12)` + 圆点组（直径 `trafficLightSize`=12、间隙 `trafficLightSpacing`=8、组宽 52）+ `AppSpacing.lg`=16 间隙，使导航控件从面板内 80 起；圆点与导航控件同垂直中心线，窗口内容坐标中心由唯一几何来源 `DesktopSidebarHeader.trafficLightCenters`（`(26, 26)`、`(46, 26)`、`(66, 26)`，距面板上缘/左缘各 12）给出，自绘圆点位于头部 widget 树内随面板滑入/滑出同帧移动，不得出现可见异步跳变（不可见命中层的 AppKit 复贴不影响外观）。每枚圆点 MUST 带 `Semantics(button: true, label)`（Close / Minimize / Zoom 走 `.tl`），MUST NOT 包裹普通 `Tooltip` 气泡（悬停提示由原生窗口管理菜单承担）；Flutter `onTap` 兜底动作保留（close 走 `windowManager.close()` 窗口关闭守卫路径、minimize 调 `windowManager.minimize()`、zoom 按 `isMaximized()` 切换 `unmaximize`/`maximize`）。通道为单一原子调用 `setTrafficLightsState`（`applyState` 一次提交 `{'visible': bool, 'centers': null 或 3 个 {x,y} 中心}`，避免显隐与叠放分离产生中间帧闪烁）；圆点组以外的头部空白维持 `DragToMoveArea` 拖窗。悬停视觉反馈：因透明原生命中层覆盖在 Flutter 视图上方接收鼠标事件，Flutter `MouseRegion` 收不到进入/离开，悬停态由 AppKit tracking area 检测并经共享通道事件 `trafficLightsHover`（bool）回传，Dart 侧 `DesktopTrafficLights.hovered`（`ValueNotifier<bool>`）接收，`applyState` 隐藏或清空 overlay（`!visible || centers == null`）时 MUST 复位为 false。`hovered == true` 时整组圆点填充色变为 `Color.lerp(base, scheme.scrim, 0.18)`（走主题 scrim，不新增硬编码色），中心以 `AppMotion.fast`（160ms）、`Curves.easeOut` 淡入并缩放显示图标：关闭 `Icons.close`（8px）、最小化 `Icons.remove`（8px）、缩放 `Icons.open_in_full`（7px），图标色 `scheme.scrim.withValues(alpha: 0.72)`；`hovered == false` 恢复原三色且无可见图标；圆点外径 12/间距 8/位置/Semantics/onTap 兜底不变。折叠胶囊与沉浸阅读不显示自绘圆点；切回顶部标签栏形态恢复独立顶栏与原生红绿灯默认位置和显示。Linux 侧边形态不渲染圆点、不留灯位。
- 当前页面刷新：刷新按钮调用当前激活标签最顶层路由注册的刷新处理器；不得改路由栈/历史/标签顺序与现场；`LoadingState` 系列页面重新走加载帧，阅读器非沉浸时重载当前章节，无处理器页面禁用；刷新中重复点击忽略。
- 设置页：medium/expanded 使用 280px 分类栏 + 1px 分隔线 + 自适应内容区；左栏分类项为内嵌圆角块（水平 `AppSpacing.sm` 外边距、`AppRadius.md`、`accentContainer` 选中、hover 叠加），禁止整行直角色块、左侧 2px 边条与尾随箭头。compact 使用单栏 push 导航。
- 菜单/下拉浮层：锚定菜单 MUST 使用与页面可区分的浮起表面——圆角 `AppRadius.lg`、1px `contentBorder`、`contentSurfaceRaised` 底色、`AppShadows.floating` 轻阴影，选项高亮用内嵌圆角块；不得用与页面同色、无边框、整行直角的菜单。设置行内的下拉（`Select`）与「当前方案」选择器共用同一规则。搜索页/搜索结果等页面级搜索栏不得在桌面壳层内再渲染返回按钮（见 §7.1 返回按钮去重）。
- 列表/详情：漫画列表、详情与阅读通过每标签独立内容栈和临时预览关联；不以并排分屏作为对照方式。不做「卡片套卡片」，分组用留白与 1px 分隔线。
- 页面内边距：标准 `AppSpacing.lg`（16）；设置类内容区块之间 `AppSpacing.xl`（24）；列表项密集区可用 `AppSpacing.sm`（8）。
- 设计一致性不变式（2026-12-27）：① 内容限宽的异步页面 loading/error/loaded MUST 共用同一居中内容帧（如详情 960 列），不得加载后横向跳变；② 工作区根容器 MUST 绘制连续 `contentSurface` 背景，侧栏面板外 `AppSpacing.sm` 缝隙在浅/深色下不得露透明或纯黑；③ 拖拽代理 MUST 保持源条目超椭圆形状与壳层表面，不得用框架默认矩形 Material 代理；Tooltip/浮层 MUST 使用主题壳层表面（暗色不得默认白底）；④ 设计一致性静态扫描与状态矩阵审计入口纳入测试门禁，缺陷记入 `doc/design-audit-2026-12-27.md`。
- 浮层/弹窗：宽屏优先就地展开（in-place），窄屏才用居中弹窗；浮层圆角 `AppRadius.lg`，阴影仅在真正浮起时使用。例外：设置第三层及更深的内容（2026-12-18 决定）不进入页面导航，一律使用居中浮动面板——宽屏面板宽 ≤ 640、高 ≤ 窗口 80%，窄屏全屏；面板带标题区与关闭按钮、Esc 关闭，面板内部允许自身再导航（面板内返回不相关应用壳层）；面板内内容同样受限宽与滚动规则约束。
- 阅读器：普通阅读保留合并的工作区标签行；工具隐藏时顶部只有这一行，工具展开时才在其下追加一行阅读器工具，不得再叠加独立标题栏形成第三行。沉浸阅读隐藏工作区标签行及非必要工作区 chrome。两者都跟随应用当前主题（不设深色例外），阅读页面本身不使用书架容器策略。

## 5. 图标系统

- 统一使用 Material Icons；未选中用 outline 变体，选中用 filled 变体（`Icons.book` / `Icons.book_outlined` 之外的现有配对按此原则）。
- 尺寸：壳层 18（`shellIconSize`），导航 24（`navIconSize`），行内图标 16–20；MUST NOT 为单个图标单独发明尺寸。
- 图标颜色跟随语义角色：默认 `shellForegroundMuted`，选中 `accent` / `onAccentContainer`，禁用 `disabledForeground`。
- 纯图形窗口控件（最小化/最大化/关闭）继续使用自绘 painter，颜色随 `colorScheme`；不要为浅色主题另存一套位图。
- 例外：工作区顶栏侧栏开关暂时复用 `assets/vscode_layout_sidebar_*.png`（见例外清单 E-01），后续可替换为 Material 图标。

## 6. 语言规范

- 用户可见文案 MUST 通过 `.tl` 读取，源 key 使用英文；新增 key MUST 同时在 `assets/translation.json` 的 `zh_CN` 与 `zh_TW` 中补条目。
- 中文文案使用简体中文书面语；动作按钮用动词（「保存」「重试」），状态用陈述句（「已保存」）；省略号使用 `…`。
- 带参文案使用 `@name` 占位符，例如 `"Image dimensions: @width × @height pixels"`，通过 `tlParams` 渲染。
- 同一概念只用一个词：Search / 搜索；Favorites / 收藏；Chapters / 章节；Reading Settings / 阅读设置。
- 禁止在 widget 中直接写用户可见的中英文字符串（`Debug` 等历史遗留见例外清单）。

## 7. Surface 规则

### 7.1 Shell（桌面外壳）

- 结构：桌面使用可收起书架侧栏 + 右侧工作区，工作区顶栏合并窗口控制、侧栏开关、搜索、历史与多标签，不再在其上叠加独立标题栏；移动形态沿用顶栏（48）。页面 MUST NOT 自造第二套窗口框架或分屏工作区。
- 壳层视觉参数（实现核对于 2026-10-20，均来自 `AppSizes` / `AppSpacing`；UX1 新增书架侧栏与标签尺寸必须先登记 token）：

| 部位 | 参数 | 值 |
|---|---|---|
| 合并工作区顶栏 | 高度 | 36（`titleBarHeight`） |
| 合并工作区顶栏 | 左右留白 | Windows/Linux 8；顶部形态 macOS 原生交通灯区 68 + 12（侧栏头部见 §4 自绘圆点） |
| 合并工作区顶栏 | 侧栏开关 | 控件 30×30，图标 18，内边距 4 |
| 合并工作区顶栏 | 窗口按钮 | 单按钮宽 46，图标区 10×10，整组 138 |
| 合并工作区顶栏 | 菜单文字 | 12px（`AppFontSize.bodySmall`），左右 8 |
| 命令中心 | 尺寸 | 320×26，圆角 8，1px 边框，内边距 4/8 |
| 移动导航顶栏 | 高度 | 48（`navTopBarHeight`），左右 16，标题 18 bold |
| 移动导航侧栏 | 宽度 | 48（`navSideRailWidth`），项 48×48，图标 24，上/下留白 16；不再是桌面 medium/expanded 主侧栏 |
| 导航底栏 | 高度 | 58（`navBottomBarHeight`），指示器 64×28 |

- 合并工作区顶栏：底色 `shellSurface`，底部 1px `shellBorder`；左侧菜单（Windows/Linux）或 macOS 交通灯留白，交通灯右侧提供侧栏开关；右侧为窗口按钮。工作区命令中心、历史与标签和这些窗口控件属于同一行，不横跨书架侧栏，也不另起独立标题栏。
- 命令中心：宽度 320、高度 26，填充 `shellSurfaceHover`，1px `shellBorder`，圆角 `AppRadius.md`，提示色 `shellForegroundMuted`，聚焦描边 `accent`。仅在 expanded（≥1200）显示；提示语随上下文变化（全局搜索 / 搜索收藏 / 搜索章节）。
- 侧栏开关：普通工作区与普通阅读均可见；不可用时禁用（`disabledForeground`）并用 tooltip 说明原因，不允许 `SizedBox.shrink` 消失。沉浸阅读按 §7.4 隐藏。窄窗口侧栏覆盖内容，Escape 或点击外部关闭，恢复宽度后还原用户偏好。
- 设置分类选中态：内嵌圆角块（水平 `AppSpacing.sm` 外边距、`AppRadius.md`、`accentContainer` 底色，hover 叠加 `AppOpacity.hover`），不再使用左侧边条；桌面端无尾随箭头。
- 侧栏悬浮面板与折叠后悬浮导航组见 §4 壳层条款；返回按钮去重覆盖页面级搜索栏（含 `SliverSearchBar` / `AppSearchBar`）。
- 壳层动效：hover/选中 160ms，导航形态切换 250ms；不做位移夸张的动画。手动与系统减少动画均生效。
- 返回按钮去重：桌面壳层（工作区顶栏或侧栏顶部）已提供前进/后退时，内容页面 MUST NOT 再渲染自身的返回按钮；返回按钮仅保留于 compact 单栏导航、模态页与独立窗口。页面通过 `WorkspacePageScope`／`Breakpoints` 判断，不得自行假设。
- 页面内点击反馈 MUST 遵循 §2.3 的无涟漪规则；旧组件（`InkWell`/`InkResponse`）同样受 `splashFactory` 约束。

### 7.2 Settings（list-detail）

- medium/expanded：左栏 280px 分类列表 + 右栏内容；打开即默认着陆第一个分类，不留半屏空白。
- compact：单栏 push；返回按钮在标题区左侧。
- 分类行高 46；图标 24 + 16 间距 + 文字；分类项为内嵌圆角块（水平 `AppSpacing.sm` 外边距、`AppRadius.md`），选中 `accentContainer` 底色、hover `AppOpacity.hover` 叠加，无左侧色条。
- 单页设置项按语义分组，低频项折叠；不在同一平面暴露三层作用域（全局 / 设备 / 单部漫画）。
- 控件按语义选择，不按历史实现：开/关语义 → Switch；2–3 个短标签（每项 ≤ 4 汉字）的互斥枚举（如「详细/紧凑」「开头/末尾」「左边/底部/右边」）→ 分段控件（所有分段同时可见、单击生效）；4+ 选项或长标签 → 下拉菜单；数值 → Slider + 可读数值；文本/路径 → 输入框 + 动作按钮。
- 复合设置行（含 `ReaderBrightnessControl` 等自带开关的行） MUST 复用同一控件列几何（右缘字段宽 `settingsControlColumnWidth`、右对齐），不得混用 `SwitchListTile` 默认内边距造成与相邻开关错位。
- 面板内列表行（阅读模式方案管理的方案行）：拖拽块 + 名称 + 操作组（上移/下移/应用/更多）在同一水平线垂直居中，不得拆成上下两行。
- 快捷键设置项单行显示：动作名在左，键位胶囊与「+」图标按钮在右，行尾只保留重置图标（行尾贴行内边距，不套用固定控件列）；不再提供「清除快捷键」按钮（删除单个键位由胶囊自身的删除完成）；不得把「添加键位」写成第二行文本按钮；无键位时以占位文案顶替胶囊；同一动作多键位时胶囊可在行内换行。重置（含行内与顶栏「全部重置」）仅当绑定与当前平台默认方案不一致时可点击，一致时禁用变灰（2026-12-19 owner）。
- 设置行布局：左侧 label 列与右侧控件列相邻，控件不贴屏幕最右；设置内容区最大宽度 800；控件列固定宽度且**控件统一靠右对齐**：Switch、按钮和下拉的右缘对齐控件列右缘，分段控件占满控件列宽度，同一页不得出现有的控件居中、有的靠右；同组行放在 `contentSurfaceRaised` 面板内（圆角 `AppRadius.lg`、1px `contentBorder`），组间 `AppSpacing.xl`。
- 滚动条属于设置面板的视口：限宽只约束内容本身，不约束滚动视口；滚动条 MUST 贴在设置面板最右侧边缘，内容在视口内居中。
- 设置分类按用户任务划分（如 阅读 / 外观与布局 / 书架与收藏 / 网络与同步 / 快捷键 / 高级与关于），就地页面导航最多二层；第三层起一律浮动面板（见 §4）。
- 设置搜索：设置栏顶部提供搜索，覆盖标题、说明与选项值，允许别名关键词；索引 MUST 来自统一的设置项描述清单，不得手写第二份索引。

### 7.3 List-detail（漫画列表与详情）

- 列表、详情与阅读通过当前标签的独立内容栈关联；宽屏也不以并排分屏作为对照方式，临时判断使用 Space 预览。
- 搜索结果以封面平铺为默认；列表项 hover 用 `shellSurfaceHover`，选中态用 `accentContainer`，不加边框动画。
- 分组标题用 18px bold + 24 上下留白；分隔线 1px `contentBorder`。详情默认信息优先，阅读优先只调整内容顺序和默认展开程度，不删除功能。
- 宽屏下详情/列表内容 MUST NOT 全部挤在左半屏：详情页采用居中限宽内容区或左右双栏（封面+元信息 / 操作+列表），主操作区与信息区按宽屏比例分配。

### 7.4 Reader

- 普通阅读工具隐藏时，顶部只有一行合并工作区顶栏，承载窗口控制／侧栏开关、历史与多标签；工具显示时在其下增加一行阅读器工具，共两行。MUST NOT 再叠加独立标题栏形成第三行。单击漫画只切换第二行阅读工具，第一行工作区标签保持可见和现场不变。
- 沉浸阅读隐藏工作区标签行、非必要工作区 chrome 与自定义标题栏（`WindowFrame.setWindowFrame(false)`）；工具显示时只保留阅读器工具行。
- 阅读器 chrome 跟随应用当前主题，不设深色例外；间距/圆角/动效/断点走 token。单击漫画任意位置切换阅读工具，底部始终只有一条进度组件。
- 阅读器内搜索目标是章节列表，命令中心提示语为「搜索章节」；不给阅读器加另一套浅色壳层。

### 7.5 Favorites

- 收藏页专属开关归位：左侧文件夹栏开关 MUST 位于收藏页自身头部 leading 侧；右侧「视图与筛选」栏开关 MUST 位于收藏页头部 actions 侧。壳层顶栏/折叠悬浮胶囊/全局布局控件 MUST NOT 再渲染仅收藏页使用的侧栏开关。
- 左侧文件夹栏：宽屏（顶部或侧边标签栏形态）MUST 为页面内常驻可折叠、可调宽面板（状态跨重启按偏好持久）；点击文件夹只切换当前目录 MUST NOT 自动折叠侧栏。仅窄窗/compact 使用覆盖式选择器/抽屉，选中后可关闭。
- 右侧栏范围：统一承载「显示（封面列表模式/列数）、排序、筛选（阅读状态/创作者/标签）」；收藏页头部 MUST 只保留单一「视图与筛选」开关（有激活筛选/非默认排序时带选中态指示）与「更多」页面动作；不再单独放置显示模式按钮或筛选弹窗入口。
- 排序持久化：每个文件夹（含本地/网络/系列适用范围）的排序方式 MUST 持久保存，切换到其他文件夹再切回、重开页面或重启后保持所选方式；默认「手动」。
- 按作者分栏（`authorManual`）简化：MUST 为纵向分组——作者头（作者名 + 该组数量；多平台别名统一收在作者管理/筛选提示中）+ 下方常规卡片网格；MUST NOT 使用横向卷轴滚动、三态「折叠/正常/展开」或栏内拖动重排。卡片拖动不用于栏内排序，保留打开/选择/拖至标签栏新建等语义，横向触控板手势继续用于前进/后退。
- 跨收藏夹作者视图：在「全部」收藏文件夹中，创作者筛选 MUST 可用；选中作者后结果 MUST 按收藏夹分组呈现（每组显示收藏夹名与数量，可进入对应文件夹并保留该作者筛选）。作者匹配继续使用规范名与别名，不改变既有收藏数据。
- 收藏页控件继续遵循 design-spec token、超椭圆圆角与 `.tl` 文案。

## 8. 例外清单

登记格式：编号 | 位置 | 偏离内容 | 原因 | 登记日期。

| 编号 | 位置 | 偏离内容 | 原因 | 登记日期 |
|---|---|---|---|---|
| E-01 | `lib/app_shell/desktop_top_bar.dart` | 侧栏开关使用 `assets/vscode_layout_sidebar_*.png` 位图而非 Material Icons | 图标表达左右栏方向比现有 Material 图标精确；后续换图标时一并移除 | 2026-10-20 |
| E-02 | `lib/features/**`（内容区，含阅读器） | 扫描到 43 处字号字面量、387 处宽高字面量、54 处硬编码颜色未迁移到 token（宽高集中在 comic_details 80、settings 63、reader 55、comic_source 46） | 本 change 的 Non-Goal 明确内容区视觉迁移由后续 change 依据本契约逐步进行；壳层与新增 UI 已全部走 token。阅读器无配色例外（跟随主题），字号/尺寸仍应在后续迁移 | 2026-10-20 |
| E-03 | `lib/components/**`（`navigation_bar.dart`、`window_frame.dart` 除外） | 扫描到 11 处字号字面量、45 处宽高字面量、14 处硬编码颜色（select/button/code/flyout 等历史共享组件） | 共享组件的取值改动会影响内容区视觉，留给内容区迁移 change 一并处理，避免本 change 夹带无关重绘 | 2026-10-20 |
| E-04 | `lib/components/window_frame.dart`（`kDebugMode` 分支） | 调试按钮文案 `Debug` 未走 `.tl` | 仅 debug 构建可见、不进入发布包；后续随手补齐翻译 key 时移除 | 2026-10-20 |
| E-05 | `button.dart:215`、`side_bar.dart:132`、`sidebar_resize_handle.dart:141` | 残留 off-scale 圆角 6 / 16（§2.2 只允许 4/8/12/999） | 第一批全局默认值只迁移默认零圆角；这几处为显式几何取值，留给圆角字面量迁移批次统一到 `AppRadius.*` / `AppRadius.pill` | 2026-12-18 |
| E-06 | `lib/components/bookshelf_workspace.dart` compact overlay | 侧栏收起 250ms 过渡期 `ModalBarrier` 仍在场并拦截点击（alpha 随 reveal 淡出） | 过渡时长内的瞬时副作用，250ms 后卸载；后续可改为淡出期间 `IgnorePointer` | 2026-12-18 |
| E-07 | `lib/features/settings/settings_panel.dart` | 面板遮罩用 `Colors.black54`；高度 80% 为组件私有常量；面板标题栏复用 `AppSizes.navTopBarHeight` | 遮罩沿用既有 `PopUpWidget`；本批只登记 `settingsPanelWidth` 一个 token，避免过度扩表；标题栏与移动顶栏同高 | 2026-12-18 |
| E-08 | `lib/components/pop_up_widget.dart`、`lib/components/panel_host.dart` | 面板入口页靠 `PanelHostScope` 宿主标记剥离外层 chrome，而非每页显式嵌入参数 | 避免约 7 处页面签名扩散，行为等价；面板内部子页读不到该标记、保持原样 | 2026-12-18 |
| E-10 | `lib/features/settings/reader.dart` 阅读器依赖行 | 9 处 `SliverAnimatedVisibility` 显隐改为分组面板内的条件渲染，失去 200ms 尺寸过渡 | 面板是盒级容器，行级 sliver 动画不再可用；显隐正确性不变 | 2026-12-18 |
| E-11 | `lib/features/settings/settings_catalog.dart` | 设置搜索清单未收录 `reader_mode.dart` 内联行（Pages per screen 等）与 `app.dart` 的 `Cache Size` 读数行；浮层内行（自定义图像处理 Enable、DNS 子项）点击只打开所属分类页、不做行内定位 | 内联行含动态标题与作用域写路径，待补 `SettingsJumpAnchor` 后登记；浮层行不在页面滚动体上无法行内滚动 | 2026-12-18 |
| E-12 | `lib/features/settings/settings_page.dart` compact 单栏 | 桌面窄窗（compact）下左栏标题区也不渲染返回按钮（由桌面工作区顶栏提供返回），与 §7.2「compact 返回按钮在标题区左侧」在桌面窄窗这一角例上不同 | 桌面壳层已提供统一前进/后退（§7.1）；移动形态无 `DesktopChromeScope`，不受影响 | 2026-12-18 |
| E-13 | `lib/features/favorites/comic_reorder_page.dart`（`flutter_reorderable_grid_view` 的 `dragChildBoxDecoration`） | 拖动代理仍可用 `BoxDecoration` 圆弧圆角 | 第三方包该参数类型锁定为 `BoxDecoration?`，无法传 `ShapeDecoration`；仅拖拽代理出现，其余卡片已超椭圆 | 2026-12-19 |
| E-14 | `lib/features/reader/brightness.dart`（compact 分支）、`lib/components/*`/`lib/features/**` 的 `InputDecoration` 边框 | 阅读器亮度 compact 面板仍用 `SwitchListTile`；文本输入框 `OutlineInputBorder` 保留圆弧；单边/无圆角 `BoxDecoration` 分割线保留 | compact 面板不在设置控件列语义内；Flutter `InputBorder` 无超椭圆变体；单边线无圆角不产生圆弧 | 2026-12-19 |
| E-15 | `lib/features/settings/keyboard_shortcuts.dart` | 快捷键行高约 56px（40 紧凑按钮 + 16 上下内边距）；多键位（3+）或极窄时键位胶囊换行 | 保持图标按钮可点尺寸与多键位可读性的折中；单键位即单行 | 2026-12-19 |
| E-16 | `lib/features/favorites/author_shelf_model.dart` / `favorites_repository.dart` | 旧作者栏三态与每作者顺序相关表/API 保留未删，但 UI 不再读写 | 数据兼容与避免删表迁移；新建作者视图仅用 `authorShelves()` 分组，旧表作为历史只读字段保留 | 2026-12-19 |
| E-17 | `lib/components/floating_nav_scope.dart` `FloatingNavLeadingYield` | 窄容器（如收藏文件夹窄面板约 240 宽）头部按可用宽度收敛避让量，小于 `floatingNavLeadingInset`(176) | 避免窄面板头部溢出；宽页头仍让满 176 | 2026-12-27 |
| E-18 | `lib/features/reader/eink_refresh.dart` | 墨水屏刷新使用硬编码纯黑/纯白 | 硬件全刷语义要求纯黑/纯白，不属于主题语义色 | 2026-12-27 |
| E-19 | `lib/features/comic_widgets/comic_tile.dart` | 封面图之上的角标/文字使用纯白/纯黑及半透明黑遮罩 | 图片内容任意明暗，纯白/黑叠加保证角标与标题可读性，不随主题表面色变化 | 2026-12-27 |
| E-20 | `lib/components/desktop_top_bar.dart`（`DesktopSidebarTrafficLights`） | 自绘 macOS 侧栏红绿灯硬编码平台语义色 `#FF5F57` / `#FEBC2E` / `#28C840`（共 3 处 `Color(0x…)`） | macOS 交通灯语义固定为系统三色，不随主题强调色或表面色变化；扁平纯色可见样式由 owner 指定（design-system v0.16） | 2026-12-27 |
