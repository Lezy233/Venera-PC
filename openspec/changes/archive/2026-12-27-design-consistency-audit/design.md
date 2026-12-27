# Design

## Decisions

### D1. 加载态共享布局帧

- `ComicPage.buildLoading()` 当前是满宽 `Column`，而 `buildContent` 用 `SliverPadding(horizontal: detailsContentHorizontalInset(width))` 限宽 960 居中；导致横向布局跳变。
- 抽出共享的居中内容帧（如 `DetailsContentFrame` / 复用 `detailsContentHorizontalInset`）应用到 loading、error、loaded 三种状态；占位内部宽度与 loaded 内容列一致（宽视口居中 960），封面/标题/按钮占位对齐最终位置，窄视口保持全宽。
- 审计所有重写 `buildLoading`/`buildError` 的 `LoadingState` 页面，若有自定义居中列/最大宽度，同样让 loading/error 共用，不带跳变；将已知范围记录进审计清单。

### D2. 壳层背景连续

- 侧栏悬浮面板 `Padding(8)` 外的 8px 缝隙目前露出底层（窗口/壳层 Material）近黑色，与内容页面底色不一致。
- 在 workspace/shell 根容器显式绘制与内容一致的 `contentSurface` 背景（覆盖整个内容区域及侧栏面板 gap），面板自身继续用 `contentSurfaceRaised` + `shellBorder` + 阴影体现层次；深色下不得出现纯黑缝隙或透明。
- 以 widget 测试断言根背景色/装饰在 light/dark 下等于内容 surface（或提供 repaint 采样），并把 surfaces 层级写入 design-spec。

### D3. 拖拽代理与 Tooltip 表面

- 竖向标签 `ReorderableListView.builder` 未提供 `proxyDecorator`，框架默认用矩形 Material/Elevation；改为自定义 `proxyDecorator`，保留标签超椭圆（`appSuperellipseFrom`/`appSurface`）、统一底色/边框/浮起阴影与缩放/过渡，拖起后仍是超椭圆块。审计其它 Reorderable/Draggable（横向标签条、收藏重排、作者/卡片拖动）的代理形状。
- `Tooltip` 未主题化，暗色下走默认亮色气泡；在 `ThemeData` 设置 `tooltipTheme` 使用壳层表面 token（`contentSurfaceHigh` 或等价、`shellBorder`、`shellForeground`、超椭圆/统一圆角，符合设计契约的圆角规则），用测试断言 theme 解析结果。
- 其余浮层/菜单在审计清单中逐项核对。

### D4. 审计工具与门禁

- 静态扫描测试（`test/design/...`）：扫描 `lib/` 中可判定违规模式（如 `BorderRadius.circular(`、非白名单 `Material(elevation:`、拖拽代理缺失、裸 `Colors.black/white` 等）；允许把既有合法例外放进明确白名单并说明原因，新违规必须失败。
- 布局/截图实验室：用 widget test 在 light/dark × compact/wide × loading/loaded 等状态生成 PNG（默认测试只做几何/颜色断言，设置环境变量时输出到 `build/design_audit/` 供人工/agent 视觉复查）；先把本 change 涉及的页面/组件纳入，提供 manifest 便于后续增补。
- 缺陷追踪：新增 `doc/design-audit-2026-12-27.md`，按「背景层级 / 默认样式漏网 / 异步布局跳变 / 原生壳层」分类记录已修与待办，每项带文件/状态/验证方式。

## Risks

- 静态扫描若全库一次性清理会膨胀 diff；允许显式 baseline/allowlist，但新增违规必须失败。
- 截图测试受字体/渲染环境影响，默认不比对全图像素 golden，而用几何/颜色/形状断言；PNG 仅作审计输出。
- 阅读器/其它异步页面的 loading 差异可能超出本 change，先登记清单，不全量返工。
