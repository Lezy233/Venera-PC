# Spec Delta

## Purpose

对 `design-system/desktop-shell` 的增量修订：侧栏改为悬浮面板、选中态改内嵌圆角块与超椭圆形状、补充无涟漪指针反馈与过渡动效、折叠侧栏悬浮导航组、页面返回按钮去重、菜单浮层表面与宽屏详情居中限宽规则。

## MODIFIED Requirements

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

### Requirement: 装饰克制

壳层 MUST NOT 使用移动端装饰（如列表选中项尾随箭头图标）；强调色使用遵循 token 系统。侧栏标签、设置分类与收藏分组的选中/悬停态 MUST 为内嵌圆角块（水平 `AppSpacing.sm` 外边距、`AppRadius.md`、选中 `accentContainer` 叠加 `AppOpacity.selectedContainer`、非选中悬停叠加 `AppOpacity.hover`，键盘焦点用圆角 accent 描边），MUST NOT 使用贴满整行的直角色块或左侧 2px 色条；所有可见圆角 MUST 采用超椭圆形状（见 `design-system/tokens`）。

#### Scenario: 设置分类选中态

- **WHEN** 用户在桌面端选中一个设置分类
- **THEN** 选中项显示为内嵌圆角块（无左侧色条、无尾随箭头），悬停其它分类时出现 hover 叠加

#### Scenario: 侧栏标签与收藏分组选中态

- **WHEN** 用户在纵向标签列表选中标签或在收藏侧栏选中分组
- **THEN** 选中项同样显示为内嵌圆角块，三处底色透明度一致（0.36）

## ADDED Requirements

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

标签栏位置为「侧边」的 macOS/Linux 形态下，侧栏折叠或紧凑覆盖层关闭且无悬停预览、且不处于沉浸阅读时，侧栏开关/后退/前进 MUST 以悬浮胶囊留在内容区左上角：高 `AppSizes.floatingNavHeight`（36）、`AppRadius.pill`、`contentSurfaceHigh` 底色、1px `shellBorder`、`AppShadows.floating`，后退/前进禁用态使用 `disabledForeground` 且保持占位。内容区顶部 MUST 让出 `floatingNavHeight + 2×AppSpacing.sm`（52）留白避免遮挡，减少动画时零时长。侧栏展开或预览可见时按钮回到侧栏头部，MUST NOT 同时存在两份。

#### Scenario: 折叠时胶囊可见

- **WHEN** 用户折叠侧边标签栏且没有悬停预览
- **THEN** 内容区左上角出现含侧栏开关/后退/前进的悬浮胶囊，内容顶部有 52 留白

#### Scenario: 展开后胶囊让位

- **WHEN** 用户点击胶囊中的侧栏开关或触发预览展开侧栏
- **THEN** 悬浮胶囊消失、内容留白归零，同组按钮出现在侧栏头部且只有一份

#### Scenario: 沉浸阅读隐藏

- **WHEN** 用户进入沉浸阅读
- **THEN** 悬浮胶囊与顶部留白都不显示

### Requirement: 菜单浮层表面

锚定菜单/下拉浮层 MUST 使用与页面可区分的浮起表面：圆角 `AppRadius.lg`、1px `contentBorder`、`contentSurfaceRaised` 底色、`AppShadows.floating`，选项高亮为内嵌圆角块（选中 `accentContainer` + 明确标记，hover/focus 叠加 `AppOpacity.hover`）；触发框 MUST 有圆角边框与明确底色。设置行 `Select` 与「当前方案」选择器（`SelectField`）共用同一浮层实现（`floating_menu.dart`）；不得使用与页面同色、无边框、整行直角高亮的菜单。

#### Scenario: 当前方案下拉

- **WHEN** 用户在设置阅读页打开「当前方案」下拉
- **THEN** 触发框显示圆角 1px 边框与底色；弹出菜单为圆角 12、带边框与浮起阴影，选中项为圆角高亮

#### Scenario: 设置行下拉一致

- **WHEN** 用户在设置行打开一个 4+ 选项的下拉
- **THEN** 菜单表面与高亮规则和「当前方案」一致

### Requirement: 宽屏详情内容居中限宽

详情页在内容视口宽度大于 960（`AppSizes.detailsContentMaxWidth`）时 MUST 将全部内容收进居中的 960 宽列；≤960 时保持全宽原布局；滚动视口保持整宽，不随内容缩窄。

#### Scenario: 宽视口居中

- **WHEN** 用户在 1400 宽视口打开漫画详情页
- **THEN** 详情全部内容位于居中的 960 宽列内，左右留白对称，滚动视口仍占满宽度

#### Scenario: 窄视口不变

- **WHEN** 用户在 700 宽视口打开漫画详情页
- **THEN** 详情内容保持全宽与原有内边距
