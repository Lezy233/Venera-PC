# Design

## Context

- 应用定位：PC 优先的独立 Flutter 漫画阅读器，桌面（Windows/macOS/Linux）为设计中心，移动端可用但不再是设计中心（`AGENTS.md` §1）。
- 既有 UI 资产：`lib/design_system/tokens.dart` / `breakpoints.dart`；`SettingRow` 及其前身 `SwitchSetting/SelectSetting/SliderSetting/CallbackSetting/PopupWindowSetting`；侧栏由 `NaviPane` + `BookshelfWorkspace` + `VerticalTabList` 组成；壳层前进/后退在 `WindowFrame` / `DesktopTopBar` / `DesktopSidebarHeader`。
- 既有契约：`design-spec.md`（执行前为 v0.3）。按「实现与契约冲突时须先更新契约」的维护规则，本轮每批实现前先更新契约。

## Decisions

### D1. 桌面优先，不分叉两套 UI

owner 2026-12-18 确认不维护移动端独立体验；`Breakpoints` 继续保留（compact 作为小窗口兜底），控件词汇与视觉由桌面定义，不再为移动端单独维护一套交互。

### D2. 设置行与控件：语义驱动，而非历史实现

- `SettingRow`：label 列弹性 + 固定 260 宽控件列（`AppSizes.settingsControlColumnWidth`），所有控件右对齐到同一列右缘；窄于 `settingsRowStackWidth`(480) 自动上下堆叠；Slider 用 `fullWidthControl` + `value` 单行数值。
- 控件语义矩阵（design-spec §7.2）：开关语义 → Switch；2–3 个短标签（2 项 ≤12 字符 / 3 项 ≤6 字符，基于控件列几何预算）→ 分段控件；4+ 或长标签 → 下拉；数值 → Slider + 数值；文本 → 输入框 + 按钮。
- 复合行（`ReaderBrightnessControl`）不反向 import settings，直接复用 `AppSizes` token 的同一几何，避免架构反向依赖。

### D3. 设置信息架构：用户任务分类 + 二级上限 + 搜索

- 分类重排为 8 个：Reading / Appearance & Layout / Explore & Search / Favorites / Network / App & Data / Keyboard shortcuts / About & Advanced；Workspace 三行迁入 Appearance & Layout。
- 就地页面最多两层；第三层起改用浮动面板（见 D4）。
- 搜索索引来自 `settings_catalog.dart` 单一描述清单（`page / titleKey / keywords / optionKeys`），由源文件扫描守卫测试保证新增设置行必须登记；跳转使用 `SettingsJumpController` + `SettingsScrollBody` 懒加载 seek + `SettingsRow` 1.2s 高亮。

### D4. 第三层设置 = 居中浮动面板

- `settings_panel.dart` 提供共享 `SettingsPanel`：宽屏宽 ≤640（`AppSizes.settingsPanelWidth`）、高 ≤窗口 80%、`AppRadius.lg`、1px `contentBorder`、`AppShadows.floating`；标题 + 关闭、Esc/遮罩关闭；compact 全屏；面板内自带嵌套 Navigator，返回只作用于面板内。
- 面板入口页通过 `PanelHostScope` 标记剥离自身外层 chrome（`PopUpWidgetScaffold`/AppBar/返回键），避免双标题与双返回。

### D5. 侧栏：悬浮面板 + 内嵌圆角选中 + 折叠悬浮胶囊

- 悬浮面板：三形态（展开/compact 覆盖/悬停预览）统一内嵌 `AppSpacing.sm`、圆角 `AppRadius.lg`、1px `shellBorder`、`contentSurfaceRaised`，预览/覆盖加 `AppShadows.floating`；内容 left 偏移仍为 `width * reveal`。
- 选中态：内嵌圆角块（水平 margin 8、`AppRadius.md`、`accentContainer` @0.36、hover 叠加 `AppOpacity.hover`），取消左侧 2px 色条与贴边直角块；纵向标签、设置分类、收藏分组三处统一。
- 折叠态：`side` 标签栏形态在 macOS/Linux 隐藏独立顶栏；侧栏不可见且非沉浸时，在内容左上角显示悬浮胶囊（`DesktopFloatingNavCluster`，高 `floatingNavHeight` = 36，`AppRadius.pill`、`contentSurfaceHigh`、1px 边、浮起阴影），内容顶部 `AnimatedPadding` 预留 36 + 2×8 = 52；侧栏展开/预览可见时胶囊让位给 `DesktopSidebarHeader`，不并存两份。

### D6. 返回按钮去重

- `shellProvidesPageBack(context)`：`DesktopChromeScope.providesPageBack` 为真，或 `WorkspacePageScope.read != null && DesktopChromeScope.maybeOf != null`。桌面壳层已提供前进/后退时不渲染 `Appbar`/`SliverAppbar`/设置左栏/history/local/reorder/搜索栏的页面级返回键；compact、模态、独立窗口保留。

### D7. 超椭圆圆角

- 采用 Flutter 原生 `RoundedSuperellipseBorder`（continuous corners）替代 `RoundedRectangleBorder` / `BoxDecoration(borderRadius:)`；`AppRadius.*` 数值不变。
- `lib/design_system/shapes.dart` 统一辅助：`appSuperellipse / appPill / AppShapes.* / appSurface / appClipRRect / appShapeClipper`；`BoxDecoration` 改 `ShapeDecoration`，`Material(borderRadius:)` 改 `Material(shape:)`，`InkWell(borderRadius:)` 改 `customBorder:`，`ClipRRect` 改 `ClipPath`。
- 不可迁移项：`InputBorder` 系无超椭圆类型；第三方包 `dragChildBoxDecoration` 类型锁定；单边/无圆角边框。全部登记 E-13/E-14。

### D8. 菜单浮层表面

- `floating_menu.dart` 提供 `showFloatingMenu` / `FloatingMenuItem`：`contentSurfaceRaised`、1px `contentBorder`、`AppRadius.lg`、`AppShadows.floating`、内嵌圆角高亮（选中 accentContainer + check）；触发框 `SelectField` 有圆角边框与底色。「当前方案」选择器与设置行 `Select` 共用。

### D9. 快捷键设置

- 单行布局：动作名无边框 Ellipsis + 键位胶囊（点击替换、× 删除）+「+」IconButton（`shortcut-add-<id>`）+ 重置 IconButton；无键位显示 `No shortcut`；捕获/冲突提示在下方紧贴提示行。
- 取消「清除快捷键」按钮；删除单键位由胶囊自身完成。
- 重置（行内与顶栏全部重置）仅在当前生效绑定集合与 `bindingsForPlatform(macOS:)` 默认集合不一致时可用（set equality of `ShortcutCodec.encode`），一致时 `onPressed: null` 变灰。

### D10. 详情页宽屏布局

- 详情页采用居中限宽内容区而非左右双栏：新增 `AppSizes.detailsContentMaxWidth = 960`；所有内容 sliver 包进 `SliverLayoutBuilder → SliverPadding → SliverMainAxisGroup`；滚动视口仍整宽；≤960 时内缩为 0，保持原几何。

### D11. 其他修复

- `ThemeData.splashFactory: NoSplash.splashFactory`（去触屏涟漪）；共享组件默认圆角改 token；侧栏收起/展开 250ms `easeOutCubic`，减少动画零时长，拖拽不加动画。
- `logs.dart` ScrollController 移入 State 并 dispose。
- 夜间调光 `ReaderBrightnessControl` 非 compact 分支改与 SettingRow 同几何的行。

## Risks / Trade-offs

- 超椭圆为 ShapeBorder 路径绘制，部分第三方 API 只收 `BorderRadius`/`BoxDecoration`（拖拽代理、InputBorder），以例外登记保留圆弧。
- 浮动面板宽度 640 < 设置最大宽 800，面板内不再叠加 800 限宽；标题栏复用 `navTopBarHeight`（48）登记 E-07。
- 折叠悬浮胶囊在 `sideTabBar` 形态下为内容预留 52px 顶部留白；`showToolbar: true` 的测试/独立宿主不显示胶囊（本地工具栏已有同组控件）。
- 设置分类重排改变了 `SettingsPage.initialPage` 的索引语义（测试与调用方按新顺序更新；生产入口无硬编码索引）。
- 快捷键多键位在窄宽仍可能在行内换行（E-15）。
