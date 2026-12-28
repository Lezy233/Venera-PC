# design-system/design-consistency Specification

## Purpose

规定异步页面 loading/error/loaded 共享布局帧、工作区壳层背景连续、拖拽代理与 Tooltip 等临时浮层使用超椭圆与壳层表面 token，以及可重复运行的设计一致性静态门禁、状态矩阵审计与缺陷清单。

## Requirements

### Requirement: 异步状态共享布局帧

内容限宽的异步页面（如宽屏漫画详情 960 居中列）的 loading、error、loaded 三种状态 MUST 使用同一内容水平帧/限宽与居中对齐：宽视口下 loading 占位与最终内容列左缘和宽度一致，窄视口保持全宽；MUST NOT 出现 loading 满宽、loaded 后跳变居中。占位页头/封面/操作区 MUST 与最终几何对齐。

#### Scenario: 宽视口加载不横向跳变

- **WHEN** 1400 宽视口打开漫画详情且数据仍在加载
- **THEN** loading 占位内容位于居中的 960 宽列内，左右留白与加载完成后的详情内容列一致，不出现全宽后收缩

#### Scenario: 窄视口保持全宽

- **WHEN** 视口宽度 ≤960 打开同一详情页
- **THEN** loading 与 loaded 都占满视口宽度，不额外缩进

### Requirement: 壳层背景连续

工作区根容器 MUST 在浅色与深色主题下绘制连续的壳层/内容背景，侧栏悬浮面板外 `AppSpacing.sm` 缝隙 MUST 显示连续背景而非透明、纯黑或窗口默认底色；相邻层次通过 `contentSurface` / `contentSurfaceRaised` + `shellBorder`/阴影表达，MUST NOT 用纯黑留白割裂侧栏。

#### Scenario: 深色模式侧栏缝隙

- **WHEN** 用户在深色主题展开侧边标签栏侧栏
- **THEN** 侧栏悬浮面板四周 8px 缝隙与内容区背景连续，不出现一圈纯黑或透明区域

### Requirement: 拖拽代理与浮层表面一致

列表/标签拖动代理 MUST 保留源条目一致的超椭圆圆角与壳层表面 token，MUST NOT 使用框架默认矩形 Material/elevation 代理；所有应用内 `ReorderableListView` MUST 显式提供 `proxyDecorator`（仅第三方锁定类型的 `ReorderableBuilder` 例外按 E-13 登记）；Tooltip、菜单等临时浮层 MUST 使用主题壳层表面/边框/前景色（浅色与深色一致），暗色下 MUST NOT 出现默认亮色白底气泡。

#### Scenario: 拖动标签代理为超椭圆

- **WHEN** 用户在竖向标签列表、横向标签条或排序对话框中拖起一个条目
- **THEN** 拖动中的代理块为与源条目一致的超椭圆形状和壳层表面样式，不出现矩形默认代理

#### Scenario: 暗色 Tooltip

- **WHEN** 深色主题下悬浮图标显示 Tooltip
- **THEN** 气泡使用深色壳层表面、边框与前景色，不是白色默认气泡

### Requirement: 设计一致性审计工具与门禁

仓库 SHALL 提供可重复运行的自动化设计一致性审计：静态扫描测试覆盖原始圆角、默认拖拽代理/elevation、裸颜色等可判定违规，白名单仅允许已登记设计例外（`design-spec.md` §8）与超椭圆辅助函数入参并写明原因；提供按浅/深主题、断点与 loading/loaded 状态渲染或几何断言的审计入口；维护缺陷清单文档记录所有发现项、状态与验证方式。审计清单中的确认缺陷 MUST 被修复或正式登记为设计例外，新增同类违规 MUST 被测试发现，而非只靠人工肉眼。

#### Scenario: 新增原始圆角被门禁拦截

- **WHEN** 开发者在非白名单 UI 文件新增 `BorderRadius.circular`
- **THEN** 设计一致性静态测试失败并指出文件与规则

#### Scenario: 审计清单可追踪

- **WHEN** 审计确认一个设计不一致缺陷
- **THEN** 在缺陷清单中有分类条目、涉及文件与验证/修复状态，且该缺陷必须已被修复或在 design-spec 例外清单登记
