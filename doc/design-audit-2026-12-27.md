# 设计一致性审计缺陷清单（2026-12-27）

- 变更：`openspec/changes/design-consistency-audit`（task 1.1 审计基础）
- 契约：`design-spec.md` v0.12 §1（超椭圆圆角）、§2（token/禁止硬编码）、§2.4（默认平面阴影）、§4 设计一致性不变式 ①②③④
- 状态：**待修** = 已确认、尚未修复；**已修** = 已修复并有回归断言；**例外候选** = 建议登记到 `design-spec.md` §8 例外清单
- 本清单只登记不返工：产品缺陷修复由 T7:E（tasks 1.2–1.4）及后续 change 负责

## 0. 审计入口

| 入口 | 作用 | 运行方式 |
|---|---|---|
| `test/design/design_consistency_scan_test.dart` | 静态门禁：扫描 `lib/` 可判定违规（原始圆角、默认拖拽代理/elevation、裸颜色等），新增违规即失败并给出文件 + 规则名 | `fvm flutter test --no-pub test/design/design_consistency_scan_test.dart` |
| `test/design/design_consistency_rules.dart` | 规则与显式白名单（每条带原因与基线数量） | — |
| `test/design/design_audit_matrix_test.dart` | 状态矩阵：按 `light/dark × compact/wide × 状态` 渲染代表性页面/组件，做几何/颜色/形状断言 | `fvm flutter test --no-pub test/design/design_audit_matrix_test.dart` |
| 同上 + `DESIGN_AUDIT_OUT` | 额外把每格 PNG、`report.md`、`manifest.json` 输出到 `build/design_audit/` | `DESIGN_AUDIT_OUT=build/design_audit fvm flutter test --no-pub test/design/design_audit_matrix_test.dart` |
| `test/design/design_audit_manifest.dart` | 审计清单（manifest）：追加 `AuditEntry` 即可扩大覆盖面 | — |

矩阵条目与缺陷的对应关系：

| 条目 id | 覆盖对象 | 状态 | 视口 | 关联缺陷 |
|---|---|---|---|---|
| `comic-details` | 漫画详情 loading / loaded | loading、loaded | compact、wide | D-02 |
| `sidebar-vertical-tabs` | 侧栏悬浮面板 + 竖向标签列表 | pinned | wide | D-01 |
| `vertical-tab-drag-proxy` | 竖向标签拖拽代理 | dragging | compact、wide | D-03 |
| `tooltip` | 侧栏图标 Tooltip 气泡 | hover | compact、wide | D-04 |

已知缺陷**不**用断言钉死当前错误值：条目只测量并登记 `violated` 现状（报告里显示「仍存在 / 已满足」），修复后报告自动翻转而测试保持通过；断言只覆盖「现在与修复后都必须成立」的不变式。

静态门禁当前基线：89 处匹配，全部登记在 `test/design/design_consistency_rules.dart` 的 `designAllowances`（含原因）。文件内匹配数超过基线即失败，低于基线则由「白名单没有过期条目」用例要求同步清理。

## 1. 背景层级（壳层 / 内容表面连续）

### D-01 深色侧栏悬浮面板外 8px 纯黑缝隙

- 状态：**待修**（T7:E task 1.3）
- 涉及文件：`lib/components/bookshelf_workspace.dart`（`_sidebarPanel` 的 `Padding(EdgeInsets.all(AppSpacing.sm))`；`_buildLayers` 根 `Stack` 未绘制背景）
- 现象：侧栏是四面内嵌 8px 的悬浮面板，面板外的 8px 缝隙没有 Flutter 侧背景，直接透出原生窗口底色（深色下近纯黑），与内容区底色割裂。
- 验证方式：矩阵条目 `sidebar-vertical-tabs`（wide × light/dark，state=pinned）采样缝隙像素 `gapColor` 与内容表面 `expectedContentSurface`；修复后两者应相等（`contentSurface` 连续）。另见 N-01。
- 当前实测（`build/design_audit/report.md`）：`gapColor = #00000000`（未绘制，透明），内容表面 dark `#ff0f1114` / light `#ffffffff`；light 下同样是透明缝隙，只是窗口底色恰好接近浅色而不如深色明显。

## 2. 默认样式漏网（框架默认形状 / 阴影 / 颜色）

### D-03 竖向标签拖拽代理为默认矩形 Material

- 状态：**待修**（T7:E task 1.4）
- 涉及文件：`lib/app_shell/workspace/vertical_tab_list.dart`（`ReorderableListView.builder` 未提供 `proxyDecorator`）
- 现象：拖起标签时框架默认代理是 `Material(elevation: 0→6)`，无 `shape`，即矩形块 + 默认阴影，源条目的超椭圆形状丢失。
- 验证方式：矩阵条目 `vertical-tab-drag-proxy`（state=dragging）读取拖拽代理 `Material` 的 `shape`/`elevation`/`color`；修复后代理应保留超椭圆形状与壳层表面。
- 门禁：规则 `reorderable_missing_proxy_decorator`（白名单条目指向本缺陷）。
- 当前实测：代理 `Material shape=null(矩形默认)`、`elevation≈5.78`（0→6 动画中），源条目本身是 `RoundedSuperellipseBorder`（断言已覆盖）。

### D-04 暗色 Tooltip 为默认白底气泡

- 状态：**待修**（T7:E task 1.4）
- 涉及文件：`lib/main.dart`（`ThemeData` 未设置 `tooltipTheme`）；气泡实现见 Flutter `Tooltip` 默认装饰（暗色 `Colors.white.withOpacity(0.9)` + `BorderRadius.circular(4)`）
- 现象：暗色主题下悬浮提示是白色气泡 + 圆弧圆角，未走壳层表面 token。
- 验证方式：矩阵条目 `tooltip`（state=hover）读取气泡 `DecoratedBox` 的底色/圆角并采样像素；修复后应命中壳层表面 token（`contentSurfaceHigh` / `contentSurfaceRaised` / `shellSurface`）。
- 门禁：规则 `theme_missing_tooltip_theme`（白名单条目指向本缺陷）。
- 当前实测：dark 气泡底色 `#e6ffffff`（白，alpha 0.9）、light `#e6616161`，圆角 `BorderRadius.circular(4.0)`（框架默认，圆弧）。

### A-01 键位胶囊仍用 `BoxDecoration(borderRadius:)` 圆弧

- 状态：**待修**（后续圆角迁移批次）
- 涉及文件：`lib/features/settings/keyboard_shortcuts.dart`
- 验证方式：规则 `box_decoration_border_radius` + `raw_circular_radius`（白名单指向本条）。
- 备注：与 A-04 同属「Flutter API 无超椭圆变体」之外的纯实现问题，可直接迁 `appSurface`。

### A-02 阅读器章节滑动指示器用 `RRect` 圆弧

- 状态：**待修**
- 涉及文件：`lib/features/reader/chapter_swipe_indicator.dart`（`RRect.fromLTRBR` + `canvas.drawRRect`）
- 验证方式：规则 `raw_circular_radius`。

### A-03 滚动指示器 painter 用 `arcToPoint` 圆弧

- 状态：**待修**
- 涉及文件：`lib/components/scroll.dart`（`_ScrollIndicatorPainter`）
- 验证方式：规则 `raw_circular_radius`。
- 备注：Canvas 路径没有超椭圆 API，迁移需要自绘超椭圆路径。

### A-04 收藏页搜索框 `OutlineInputBorder` 取值 off-scale（6）

- 状态：**待修**
- 涉及文件：`lib/features/favorites/local_favorites_page.dart`
- 验证方式：规则 `raw_circular_radius`（E-14 已登记 `OutlineInputBorder` 保留圆弧；此处另记 off-scale 取值）。

### A-05 归档下载对话框仍用 `RoundedRectangleBorder`

- 状态：**待修**
- 涉及文件：`lib/features/comic_details/archive_download_dialog.dart`（`ExpansionTile.shape` / `collapsedShape`）
- 验证方式：规则 `rounded_rectangle_border`。

### A-06 非零 / 条件 `elevation` 阴影未走 `AppShadows.floating`

- 状态：**待修**
- 涉及文件：`lib/components/menu.dart`（8）、`lib/components/message.dart`（2 × 2）、`lib/features/reader/brightness.dart`（8）、`lib/foundation/app_page_route.dart`（6）、`lib/components/appbar.dart`（`_scrolledUnder ? 2 : 0`、`shrinkOffset == 0 ? 0 : 2`）、`lib/features/reader/chapter_navigation_button.dart`（`visible ? 2 : 0`）
- 验证方式：规则 `elevation_shadow_nonzero` / `elevation_shadow_unresolved`。
- 备注：`lib/components/gesture.dart` 的 `PhysicalShape` + `appShapeClipper` hover 浮起形状已是超椭圆，保留在白名单中不算缺陷。

### A-07 墨水屏刷新硬编码纯黑 / 纯白

- 状态：**例外候选**（建议登记 `design-spec.md` §8）
- 涉及文件：`lib/features/reader/eink_refresh.dart`（4 处）
- 验证方式：规则 `bare_black_white_color`（白名单写明硬件语义）。
- 备注：墨水屏全刷必须纯黑/纯白，不属于主题语义色；与 §2「禁止硬编码颜色」的意图不冲突，但需要在契约里显式登记。

### A-08 详情 loading 占位 Shimmer 高亮色硬编码

- 状态：**待修**
- 涉及文件：`lib/features/comic_details/comic_page.dart`（`Colors.grey.shade700` / `Colors.white`）
- 验证方式：规则 `bare_black_white_color`。

### A-09 其余 `ReorderableListView` 缺少 `proxyDecorator`

- 状态：**待修**（T7:E task 1.4 的审计范围）
- 涉及文件：`lib/app_shell/workspace/workspace_tab_strip.dart`（横向标签条）、`lib/features/favorites/folder_order_dialog.dart`、`lib/features/settings/reader_presets.dart`
- 验证方式：规则 `reorderable_missing_proxy_decorator`；可在矩阵中追加对应条目（`design_audit_manifest.dart`）。

### A-10 裸 `Colors.black` / `Colors.white` 共 38 处

- 状态：**待修**（E-02 / E-03 登记的内容区与共享组件迁移范围）
- 涉及文件：`lib/components/{async_confirm_dialog,button,flyout,input_dialog,pop_up_widget,select_dialog,side_bar}.dart`、`lib/features/{comic_details/archive_download_dialog,comic_details/comic_page,comic_details/favorite,comic_widgets/comic_tile,favorites/favorite_actions,favorites/favorite_metadata_dialog,favorites/favorites_page,favorites/folder_order_dialog,reader/brightness,reader/eink_refresh,reader/image_selection,settings/logs,settings/setting_components,settings/settings_panel}.dart`
- 验证方式：规则 `bare_black_white_color`（逐文件基线）。
- 备注：多数是遮罩（`Colors.black54`）与封面图之上的白色角标/文字，语义上不适合主题表面色；迁移时应先区分「遮罩/图片叠加」与「主题表面」两类。

## 3. 异步布局跳变

### D-02 漫画详情 loading 满宽 → loaded 居中跳变

- 状态：**待修**（T7:E task 1.2）
- 涉及文件：`lib/features/comic_details/comic_page.dart`（`buildLoading()` → `_ComicPageLoadingPlaceHolder` 为满宽 `Column`；`buildContent()` 用 `SliverPadding(horizontal: detailsContentHorizontalInset(width))` 限宽 960 居中）
- 现象：宽视口下加载占位铺满整宽，数据到达后内容收缩到居中 960 列，出现横向跳变。
- 验证方式：矩阵条目 `comic-details`（compact/wide × light/dark，state=loading/loaded）记录 `loadingFrameLeft/Right` 与 `loadedFrameLeft/Right`；宽视口下两者应一致。已断言的不变式：loaded 内容列落在 `detailsContentHorizontalInset(width) ± 16` 内、滚动视口保持整宽。
- 当前实测：wide（1400）loading 内容帧 `[0, 1400]` vs loaded 内容帧 `[220, 1180]`（跳变 220px）；compact（700）两者都是 `[0, 700]`，不跳变。
- 备注：审计范围内其它自定义 `buildLoading`/`buildError` 页面本轮未逐一渲染，后续可按 manifest 追加条目。

## 4. 原生壳层

### N-01 原生窗口底色未被 Flutter 根容器覆盖（与 D-01 同源）

- 状态：**待修**（随 T7:E task 1.3 一并处理）
- 涉及文件：`lib/components/bookshelf_workspace.dart`（根 `Stack`）、`lib/components/navigation_bar.dart`（`BookshelfWorkspace` 的生产挂载点）
- 现象：侧栏面板外的缝隙露出的不是 Flutter 绘制的颜色，而是原生窗口底色（Linux/Windows 窗口默认底色，深色下近纯黑）。
- 验证方式：矩阵条目 `sidebar-vertical-tabs` 的 `gapColor`（未覆盖时采样为透明/近黑）；修复方式是在 workspace/shell 根容器显式绘制 `contentSurface`。

### 本轮未发现新的原生壳层问题

macOS 原生红绿灯定位、窗口按钮与标题栏留白由 `design-spec.md` §4/§7.1 覆盖，本轮静态扫描与状态矩阵未发现新的原生壳层缺陷；后续新增原生壳层改动时应先补矩阵条目再改代码。
