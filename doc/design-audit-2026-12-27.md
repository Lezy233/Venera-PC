# 设计一致性审计缺陷清单（2026-12-27）

- 变更：`openspec/changes/design-consistency-audit`（task 1.1 审计基础，T7:E 收口 1.2–1.5）、`openspec/changes/design-audit-cleanup`（清零 A-01–A-10）
- 契约：`design-spec.md` v0.13 §1（超椭圆圆角）、§2（token/禁止硬编码）、§2.4（默认平面阴影）、§4 设计一致性不变式 ①②③④、§8 例外清单（含 E-18/E-19）
- 状态：**待修** = 已确认、尚未修复；**已修** = 已修复并有回归断言；**例外候选** = 建议登记到 `design-spec.md` §8 例外清单
- T7:E（tasks 1.2–1.4）修掉 D-01 / D-02 / D-03 / D-04 与 N-01（四个矩阵条目全部翻为「已满足」）
- T8:A（`design-audit-cleanup` 1.1）修掉 A-01 / A-02 / A-03 / A-04 / A-05 / A-08；T8:B（1.2）修掉 A-06 / A-10 并把 A-07 / A-10 的墨水屏纯黑纯白、封面图叠加登记为 `design-spec.md` §8 的 E-18 / E-19；T8:C（1.3）抽出共享超椭圆拖拽代理并修掉 A-09（三处 `ReorderableListView` 全部改用 `lib/design_system/drag_proxy.dart` 的 `appDragProxy`）；收口（1.4）已统一刷新全部 A 条目状态、白名单收缩到仅合法例外/超椭圆入参（全量 6202 通过 / 150 跳过 / 0 失败）

## 0. 审计入口

| 入口 | 作用 | 运行方式 |
|---|---|---|
| `test/design/design_consistency_scan_test.dart` | 静态门禁：扫描 `lib/` 可判定违规（原始圆角、默认拖拽代理/elevation、裸颜色等），新增违规即失败并给出文件 + 规则名 | `fvm flutter test --no-pub test/design/design_consistency_scan_test.dart` |
| `test/design/design_consistency_rules.dart` | 规则与显式白名单（每条带原因与基线数量） | — |
| `test/design/design_audit_matrix_test.dart` | 状态矩阵：按 `light/dark × compact/wide × 状态` 渲染代表性页面/组件，做几何/颜色/形状断言 | `fvm flutter test --no-pub test/design/design_audit_matrix_test.dart` |
| 同上 + `DESIGN_AUDIT_OUT` | 额外把每格 PNG、`report.md`、`manifest.json` 输出到 `build/design_audit/` | `DESIGN_AUDIT_OUT=build/design_audit fvm flutter test --no-pub test/design/design_audit_matrix_test.dart` |
| `test/design/design_audit_manifest.dart` | 审计清单（manifest）：追加 `AuditEntry` 即可扩大覆盖面 | — |

矩阵条目与缺陷的对应关系：

| 条目 id | 覆盖对象 | 状态 | 视口 | 关联缺陷 | 本轮结果（T7:E 后） |
|---|---|---|---|---|---|
| `comic-details` | 漫画详情 loading / loaded | loading、loaded | compact、wide | D-02 | 已满足 |
| `sidebar-vertical-tabs` | 侧栏悬浮面板 + 竖向标签列表 | pinned | wide | D-01 | 已满足 |
| `vertical-tab-drag-proxy` | 竖向标签拖拽代理 | dragging | compact、wide | D-03 | 已满足 |
| `horizontal-tab-drag-proxy` | 横向标签条拖拽代理（T8:C 新增） | dragging | compact、wide | A-09 | 已满足 |
| `tooltip` | 侧栏图标 Tooltip 气泡 | hover | compact、wide | D-04 | 已满足 |

已知缺陷**不**用断言钉死当前错误值：条目只测量并登记 `violated` 现状（报告里显示「仍存在 / 已满足」），修复后报告自动翻转而测试保持通过；断言只覆盖「现在与修复后都必须成立」的不变式。

静态门禁当前基线：**20 条白名单、共 42 处匹配**，全部登记在 `test/design/design_consistency_rules.dart` 的 `designAllowances`（含原因）。文件内匹配数超过基线即失败，低于基线则由「白名单没有过期条目」用例要求同步清理。

基线演变：53 条 / 86 处（T7:E 收口）→ 47 条 / 78 处（T8:A 1.1：删 `scroll` / `chapter_swipe_indicator` / `keyboard_shortcuts` ×2 / `archive_download_dialog` / `comic_page`，`shapes.dart` 超椭圆入口 8→9）→ 23 条 / 45 处（T8:B 1.2：删 A-06 的 6 条 elevation 白名单与 A-10 的 18 条裸黑白色白名单，`comic_tile.dart` 封面卡片投影改用 `colorScheme.shadow` 后 10→8）→ 20 条 / 42 处（T8:C 1.3：删 A-09 的 3 条 `reorderable_missing_proxy_decorator` 白名单，横向标签条 / 收藏文件夹排序 / 阅读方案排序全部改用共享 `appDragProxy`）。剩余条目只有：超椭圆入参 / Flutter 与第三方锁定类型（`Scrollbar.radius`、`InputBorder`、`BoxDecoration?`）/ E-05 / E-13 / E-14 / 已登记例外的 E-18（4 处）与 E-19（8 处）、一条 `lib/components/gesture.dart` 的合法超椭圆 hover 浮起；`reorderable_missing_proxy_decorator` 归零。

## 1. 背景层级（壳层 / 内容表面连续）

### D-01 深色侧栏悬浮面板外 8px 纯黑缝隙

- 状态：**已修**（T7:E task 1.3）
- 涉及文件：`lib/components/bookshelf_workspace.dart`（`build()` 根 `ColoredBox(key: 'bookshelf-workspace-background', color: contentSurface)` 覆盖整块工作区）、`lib/app_shell/workspace/desktop_workspace.dart`（工作区根 `Material` 改为 `contentSurface`）
- 现象：侧栏是四面内嵌 8px 的悬浮面板，面板外的 8px 缝隙没有 Flutter 侧背景，直接透出原生窗口底色（深色下近纯黑），与内容区底色割裂。
- 修复：workspace/shell 根显式绘制连续 `contentSurface` 背景；面板仍是 `contentSurfaceRaised` + 1px `shellBorder` + `AppShadows.floating` 的悬浮卡，层次不变。
- 验证方式：矩阵条目 `sidebar-vertical-tabs`（wide × light/dark，state=pinned）采样缝隙像素 `gapColor` 与内容表面 `expectedContentSurface`；两者相等即连续。另见 N-01。
- 实测（T7:E 后，`build/design_audit/report.md`）：`gapColor = #ff0f1114` == dark 内容表面（修复前 `#00000000` 透明）；light `gapColor = #ffffffff` == light 内容表面。矩阵结果 **已满足**（修复前「仍存在」）。
- 回归断言：`test/app_shell/bookshelf_sidebar_panel_test.dart` 断言根背景 token == `contentSurface` 且覆盖整块工作区（light/dark 两格）。

## 2. 默认样式漏网（框架默认形状 / 阴影 / 颜色）

### D-03 竖向标签拖拽代理为默认矩形 Material

- 状态：**已修**（T7:E task 1.4）
- 涉及文件：`lib/app_shell/workspace/vertical_tab_list.dart`（`ReorderableListView.builder` 提供 `proxyDecorator: _tabDragProxy`）
- 现象：拖起标签时框架默认代理是 `Material(elevation: 0→6)`，无 `shape`，即矩形块 + 默认阴影，源条目的超椭圆形状丢失。
- 修复：自定义代理保留源条目自身的超椭圆 Material，并在其后叠一块同几何的超椭圆浮起表面（`ValueKey('vertical-tab-drag-proxy')`：`contentSurfaceRaised` 底色、`AppRadius.md` 超椭圆、1px `shellBorder`、`AppShadows.floating` 随拖起动画淡入）；不再产生任何 `elevation > 0` 的 Material。
- 验证方式：矩阵条目 `vertical-tab-drag-proxy`（state=dragging）断言代理表面为 `RoundedSuperellipseBorder` + `contentSurfaceRaised` + `shellBorder`，并登记是否仍有 elevation 代理 Material。
- 门禁：规则 `reorderable_missing_proxy_decorator`；本文件的白名单已删除（再缺代理即失败）。
- 实测（T7:E 后）：框架默认 elevation 代理 0 处；代理表面 `RoundedSuperellipseBorder`，dark `#ff191c1f` / light `#fff3f3f8`（`contentSurfaceRaised`）。矩阵结果 **已满足**（修复前「仍存在」：`shape=null`、`elevation≈5.78`）。
- 回归断言：`test/app_shell/vertical_tab_list_test.dart`（拖起后无 elevation Material、代理为超椭圆 + 壳层表面 + 浮起阴影）。

### D-04 暗色 Tooltip 为默认白底气泡

- 状态：**已修**（T7:E task 1.4）
- 涉及文件：`lib/main.dart`（`ThemeData.tooltipTheme`）、`lib/design_system/theme.dart`（共享的 `appTooltipTheme`）
- 现象：暗色主题下悬浮提示是白色气泡 + 圆弧圆角，未走壳层表面 token。
- 修复：`tooltipTheme` 用 `contentSurfaceHigh` 底、`AppRadius.sm` 超椭圆、1px `shellBorder`、`AppShadows.floating`、`shellForeground` 文字（字体族跟随 `ThemeData`），padding 走 `AppSpacing`；审计 harness 与 `lib/main.dart` 共用同一构造。
- 验证方式：矩阵条目 `tooltip`（state=hover）读取气泡 `DecoratedBox` 的底色/圆角并采样像素；修复后应命中壳层表面 token（`contentSurfaceHigh` / `contentSurfaceRaised` / `shellSurface`）。
- 门禁：规则 `theme_missing_tooltip_theme`；`lib/main.dart` 的白名单已删除（再出现无 `tooltipTheme` 的 `ThemeData` 即失败）。
- 实测（T7:E 后）：dark 气泡底色 `#ff282a2e`（`contentSurfaceHigh`）、light `#ffe7e8ed`，圆角 `RoundedSuperellipseBorder`（半径 `AppRadius.sm`）。矩阵结果 **已满足**（修复前「仍存在」：dark `#e6ffffff` 白底 + 圆弧 4）。
- 回归断言：`test/design_system/tooltip_theme_test.dart`（light/dark 主题字段与真实气泡渲染）。

### A-01 键位胶囊仍用 `BoxDecoration(borderRadius:)` 圆弧

- 状态：**已修**（T8:A，`design-audit-cleanup` 1.1）
- 涉及文件：`lib/features/settings/keyboard_shortcuts.dart`
- 修复：键位胶囊改 `appSurface(radius: AppRadius.pill, side:)` 超椭圆，`ClickInkWell` 改用 `customBorder: appPill()`。
- 验证方式：规则 `box_decoration_border_radius` + `raw_circular_radius` 白名单已删；`test/features/settings/keyboard_shortcuts_test.dart` 断言 `ShapeDecoration` + 超椭圆 pill。
- 备注：与 A-04 不同，这是纯实现问题，已直接迁移。

### A-02 阅读器章节滑动指示器用 `RRect` 圆弧

- 状态：**已修**（T8:A，`design-audit-cleanup` 1.1）
- 涉及文件：`lib/features/reader/chapter_swipe_indicator.dart`（`_ProgressPainter`）
- 修复：`RRect.fromLTRBR`/`drawRRect` 改 `appSuperellipsePath(..., radius: AppRadius.pill)` + `drawPath`（`lib/design_system/shapes.dart` 新辅助）；保留进度宽度、胶囊端头与零尺寸提前返回。
- 验证方式：规则 `raw_circular_radius` 白名单已删；`test/features/reader/chapter_swipe_indicator_test.dart` 覆盖胶囊端头/越界/零尺寸。

### A-03 滚动指示器 painter 用 `arcToPoint` 圆弧

- 状态：**已修**（T8:A，`design-audit-cleanup` 1.1）
- 涉及文件：`lib/components/scroll.dart`（`_ScrollIndicatorPainter`）
- 修复：D 形 `arcToPoint` 路径改 `appSuperellipseCapPath`（`shapes.dart`），同一 Path 用于 `drawShadow` 与填充。
- 验证方式：规则 `raw_circular_radius` 白名单已删；`test/design_system/app_scrollbar_lifecycle_test.dart` 断言右缘齐平/左端圆头/零尺寸不抛错。

### A-04 收藏页搜索框 `OutlineInputBorder` 取值 off-scale（6）

- 状态：**已修**（T8:A，`design-audit-cleanup` 1.1）
- 涉及文件：`lib/features/favorites/local_favorites_page.dart`
- 修复：`OutlineInputBorder` 半径从 6 改为 `AppRadius.md`(8)，并注释 E-14 仍允许 InputBorder 圆弧。
- 验证方式：规则 `raw_circular_radius` 白名单原因更新为 E-14 + 半径已统一到 `AppRadius.md`（Flutter `InputBorder` 无超椭圆变体，属登记例外）。

### A-05 归档下载对话框仍用 `RoundedRectangleBorder`

- 状态：**已修**（T8:A，`design-audit-cleanup` 1.1）
- 涉及文件：`lib/features/comic_details/archive_download_dialog.dart`（`ExpansionTile.shape` / `collapsedShape`）
- 修复：改 `appSuperellipse()` ShapeBorder。
- 验证方式：规则 `rounded_rectangle_border` 白名单已删；`test/features/comic_details/archive_download_dialog_test.dart` 断言 shape/collapsedShape 为超椭圆且无 `RoundedRectangleBorder`。

### A-06 非零 / 条件 `elevation` 阴影未走 `AppShadows.floating`

- 状态：**已修**（T8:B，`design-audit-cleanup` 1.2）
- 涉及文件：`lib/components/menu.dart`（8）、`lib/components/message.dart`（2 × 2）、`lib/features/reader/brightness.dart`（8）、`lib/foundation/app_page_route.dart`（6）、`lib/components/appbar.dart`（`_scrolledUnder ? 2 : 0`、`shrinkOffset == 0 ? 0 : 2`）、`lib/features/reader/chapter_navigation_button.dart`（`visible ? 2 : 0`）
- 修复：真正浮起的容器改 `Material(elevation: 0)` + 超椭圆 `appSurface(..., shadows: AppShadows.floating(scheme))`——锚定菜单（`AppRadius.sm`）、Toast（`AppRadius.sm`）、阅读器亮度面板（`AppRadius.md`）、章节导航按钮（原 16）、`ContentDialog`（`Dialog` 自身改 `backgroundColor: Colors.transparent` + `elevation: 0`，表面与投影交给内容外的 `appSurface`）；`lib/foundation/app_page_route.dart` 的 `PhysicalModel(elevation: 6)` 只贡献矩形硬裁剪，改为 `ClipRect(clipBehavior: Clip.hardEdge)`；两个带条件 elevation 的顶栏改为 0 elevation + 滚动后 1px `shellBorder`（`AppSizes.hairline`）分隔线（§2.4 默认平面）。圆角、表面色、内容与命中区均未变。
- 验证方式：规则 `elevation_shadow_nonzero`（4 条白名单已删）/ `elevation_shadow_unresolved`（appbar 与章节导航 2 条白名单已删，只剩 `lib/components/gesture.dart` 一条合法例外）。
- 回归断言：`test/design/flat_surface_tokens_test.dart` 渲染锚定菜单、Toast、阅读器亮度面板、章节导航按钮与 `ContentDialog`，断言树内没有 `elevation > 0` 的 `Material`，且存在承载 `AppShadows.floating(scheme)` 的超椭圆表面。
- 备注：`lib/components/gesture.dart` 的 `PhysicalShape` + `appShapeClipper` hover 浮起形状已是超椭圆，阴影来自 Tween，保留在白名单中不算缺陷。

### A-07 墨水屏刷新硬编码纯黑 / 纯白

- 状态：**例外**（E-18，`design-spec.md` v0.13 §8 已登记，T8:B）
- 涉及文件：`lib/features/reader/eink_refresh.dart`（4 处）
- 验证方式：规则 `bare_black_white_color`（白名单条目写明 E-18）。
- 备注：墨水屏全刷必须纯黑/纯白，不属于主题语义色；与 §2「禁止硬编码颜色」的意图不冲突，已在契约例外清单显式登记，扫描白名单只保留这 4 处与 E-19 的 8 处。

### A-08 详情 loading 占位 Shimmer 高亮色硬编码

- 状态：**已修**（T8:A，`design-audit-cleanup` 1.1）
- 涉及文件：`lib/features/comic_details/comic_page.dart`（`_ComicPageLoadingPlaceHolder`）
- 修复：Shimmer 高亮色从 `Colors.grey.shade700/Colors.white` 改为 `colorScheme.surfaceBright`，浅/深主题都亮于占位底色 `surfaceContainerLow`。
- 验证方式：规则 `bare_black_white_color` 白名单已删；详情 loading/loaded 布局与矩阵不变量测试通过。

### A-09 其余 `ReorderableListView` 缺少 `proxyDecorator`

- 状态：**已修**（T8:C，`design-audit-cleanup` 1.3）
- 涉及文件：`lib/app_shell/workspace/workspace_tab_strip.dart`（横向标签条）、`lib/features/favorites/folder_order_dialog.dart`、`lib/features/settings/reader_presets.dart`；共享代理 `lib/design_system/drag_proxy.dart`（新文件，已登记 `doc/architecture/dependency_baseline.json` 的 `ui_files`）；`lib/app_shell/workspace/vertical_tab_list.dart` 改用同一 helper（删除私有 `_tabDragProxy` / `_floatingShadows`，`vertical-tab-drag-proxy` key 与既有断言不变）
- 修复：竖向标签的 `_tabDragProxy` 抽成共享 `appDragProxy`——条目保持自身表面，身后浮一块同几何的超椭圆浮起表面（`contentSurfaceRaised` 底色、`AppRadius.md` 超椭圆、1px `shellBorder`、`AppShadows.floating` 随 lift 淡入），参数化横向/纵向留白、圆角、表面 key 与 `clipChild`；代理只给条目一层透明 `Material`（elevation 0，代理构建在 overlay 里，条目需要 Material 祖先），不再产生任何 `elevation > 0` 的 Material。横向标签条（条目自身画矩形底色，另 `clipChild: true` 裁到同轮廓）、收藏文件夹排序、阅读方案排序（`verticalInset: AppSpacing.sm` 贴合条目自身纵向内边距）三处 `ReorderableListView` 全部提供 `proxyDecorator`，各自拖拽/重排/`onReorder(Item)` 语义与高亮不变。
- 验证方式：规则 `reorderable_missing_proxy_decorator`（三条白名单已删，规则归零，再缺代理即失败）；矩阵条目 `horizontal-tab-drag-proxy`（state=dragging，compact/wide × light/dark）断言代理表面为 `RoundedSuperellipseBorder` + `contentSurfaceRaised` + `shellBorder`，并登记是否仍有 elevation 代理 Material。
- 矩阵结果（T8:C 后）：`horizontal-tab-drag-proxy` 四格全部 **已满足**（框架默认 elevation 代理 0 处）。
- 回归断言：`test/design_system/drag_proxy_test.dart`（共享 helper 的超椭圆/壳层表面/无 elevation Material、留白与圆角参数、阴影随 lift 淡入、`clipChild`）；`test/app_shell/workspace_tab_strip_test.dart`、`test/features/favorites/folder_order_ownership_test.dart`、`test/features/settings/reader_preset_ordering_test.dart` 各自拖起条目后断言代理为超椭圆 + 壳层表面 + 浮起阴影且树内无 `elevation > 0` 的 Material；`test/app_shell/vertical_tab_list_test.dart` 原有代理断言保持通过。
- 审计结论（T7:E 1.4）：三处拖拽代理都走框架默认 `Material(elevation: 0→6)`，形状是矩形，与 D-03 同因；竖向标签已用 `lib/app_shell/workspace/vertical_tab_list.dart` 的 `_tabDragProxy` 修复，横向标签条与两个排序对话框可在后续 change 复用同一做法（`contentSurfaceRaised` + `AppRadius.md` 超椭圆 + `shellBorder` + `AppShadows.floating`）。
- 另核对的拖拽/浮层（T7:E 1.4）：`lib/features/favorites/comic_reorder_page.dart` 与 `lib/features/settings/setting_components.dart` 用第三方 `ReorderableBuilder`，其 `dragChildBoxDecoration` 类型锁定为 `BoxDecoration?`（E-13 已登记，无法传超椭圆）；`lib/components/gesture.dart` 的 hover 浮起是 `PhysicalShape` + `appShapeClipper` 超椭圆（保留白名单）；锚定菜单 `lib/components/menu.dart`、`lib/components/flyout.dart`、设置第三层浮动面板 `lib/features/settings/settings_panel.dart` 均已是超椭圆 + `contentSurfaceRaised`/`shellBorder`/浮起阴影，颜色走 token；`lib/components/menu.dart` 的 `elevation: 8` 已由 T8:B（A-06）改为 0 elevation + `AppShadows.floating`。

### A-10 裸 `Colors.black` / `Colors.white` 共 38 处

- 状态：**已修**（T8:B，`design-audit-cleanup` 1.2）；只剩 E-18 / E-19 两处已登记例外
- 涉及文件：`lib/components/{async_confirm_dialog,button,flyout,input_dialog,pop_up_widget,select_dialog,side_bar}.dart`、`lib/features/{comic_details/archive_download_dialog,comic_details/comic_page,comic_details/favorite,comic_widgets/comic_tile,favorites/favorite_actions,favorites/favorite_metadata_dialog,favorites/favorites_page,favorites/folder_order_dialog,reader/brightness,reader/eink_refresh,reader/image_selection,settings/logs,settings/setting_components,settings/settings_panel}.dart`
- 修复（按语义分三类迁移）：
  * 遮罩 / 对话框 barrier：`DialogTheme.barrierColor ?? Colors.black54`（8 处对话框）、`PopUpWidget` / `SideBarRoute` / `_SettingsPanelRoute` 的 route barrier 一律改 `appBarrierColor(context)`（`lib/design_system/theme.dart`：`colorScheme.scrim` @ 0.54，与 `Colors.black54` 同 alpha）；面板/侧栏/选区的变暗遮罩（`flyout`、`favorites_page` 的 0.36、`image_selection` 的 `withAlpha(50)`、阅读器亮度 `scrim.withValues(alpha: opacity)`）保留原 alpha/opacity 计算，只换 `colorScheme.scrim`。
  * 阴影 / 压暗：`button.dart` hover 阴影 → `scheme.shadow` @0.1；`favorite.dart` 的 `Color.lerp(..., Colors.black, 0.2)` → `scheme.shadow`；第三方拖拽代理阴影 `Colors.black12` → `scheme.shadow.withValues(alpha: 0.12)`；`comic_tile.dart` 卡片投影 → `scheme.shadow` @0.2 / @0.16。
  * 白色高光与徽标：`pop_up_widget.dart` / `side_bar.dart` 深色白色高光（`Colors.white.withAlpha(50)`）→ 1px `shellBorder`（`AppSizes.hairline`）前景描边，不再用白色发光；`logs.dart` 级别徽标文字按底色配 `onError` / `onErrorContainer` / `onPrimaryContainer`。
- 保留（已登记例外）：`lib/features/reader/eink_refresh.dart` 4 处（**E-18** 墨水屏全刷纯黑/纯白）、`lib/features/comic_widgets/comic_tile.dart` 8 处（**E-19** 封面图之上的角标/文字与半透明黑遮罩；卡片自身投影已迁走）。
- 验证方式：规则 `bare_black_white_color`（20 条白名单删到 2 条：`eink_refresh` 4 处、`comic_tile` 8 处，基线共 12 处）。
- 回归断言：`test/design/flat_surface_tokens_test.dart` 用自定义 `scrim` 断言 `appBarrierColor` 与 `PopUpWidget` 的 route barrier 跟着主题（不再是 `Colors.black54`），并断言日志级别徽标文字取 `onError` / `onErrorContainer` / `onPrimaryContainer`。
- 备注：`E-07` 里 `settings_panel.dart` 的 `Colors.black54` 依赖随本次迁移消失，E-07 只剩面板高度常量与标题栏高度两项。

## 3. 异步布局跳变

### D-02 漫画详情 loading 满宽 → loaded 居中跳变

- 状态：**已修**（T7:E task 1.2）
- 涉及文件：`lib/features/comic_details/comic_page.dart`（新增 `DetailsContentFrame`；`buildLoading()` 与 `buildError()` 都套在同一内容帧里）
- 现象：宽视口下加载占位铺满整宽，数据到达后内容收缩到居中 960 列，出现横向跳变。
- 修复：loading / error / loaded 共用同一水平帧——loaded 用 `SliverPadding(horizontal: detailsContentHorizontalInset(width))`（滚动条留在窗格右缘），loading 与 error 用 `DetailsContentFrame`（同一个 `detailsContentHorizontalInset`）；占位的页头、封面、标题块与操作按钮落在最终几何上。
- 验证方式：矩阵条目 `comic-details`（compact/wide × light/dark，state=loading/loaded）记录 `loadingFrameLeft/Right` 与 `loadedFrameLeft/Right`；宽视口下两者应一致。已断言的不变式：loaded 内容列落在 `detailsContentHorizontalInset(width) ± 16` 内、滚动视口保持整宽。
- 实测（T7:E 后）：wide（1400）loading `[220, 1180]` == loaded `[220, 1180]`（修复前 `[0, 1400]` vs `[220, 1180]`）；compact（700）两者都是 `[0, 700]`。矩阵结果 **已满足**（修复前「仍存在」）。
- 回归断言：`test/features/comic_details/details_wide_layout_test.dart` 在 1400 / 1200 / 960 / 700 四个视口断言 loading 占位帧 == loaded 内容帧（含占位页头与封面左缘），并断言 error 页同帧（1400 / 700）。
- 其它 `buildLoading`/`buildError` 审计（T7:E 1.2 补充）：全库只有 `ComicPage` 重写了 `buildLoading`/`buildError`；`LoadingState` / `MultiPageLoadingState` 的默认 loading 是居中 spinner（没有内容列，不存在横向帧跳变），`explore_page.dart`（`MultiPageLoadingState`）与 `ReaderWithLoading`（`LoadingState`）均用默认 spinner，`ReaderWithLoading.buildContent` 的阅读器本体不限宽，无需内容帧。设置页虽把内容限宽 800（`settingsContentHorizontalInset`），但它的 loading/error 走默认居中 spinner，同样不跳变；后续若给设置页加自定义占位，按 `DetailsContentFrame` 同法共帧。

## 4. 原生壳层

### N-01 原生窗口底色未被 Flutter 根容器覆盖（与 D-01 同源）

- 状态：**已修**（随 T7:E task 1.3 一并处理）
- 涉及文件：`lib/components/bookshelf_workspace.dart`（`build()` 根 `ColoredBox` 绘制 `contentSurface`）、`lib/app_shell/workspace/desktop_workspace.dart`（工作区根 `Material` 用 `contentSurface`）、`lib/components/navigation_bar.dart`（`BookshelfWorkspace` 的生产挂载点）
- 现象：侧栏面板外的缝隙露出的不是 Flutter 绘制的颜色，而是原生窗口底色（Linux/Windows 窗口默认底色，深色下近纯黑）。
- 修复：shell 根容器先画一层 `contentSurface`（`lib/main.dart` 的 `Material(color: Colors.transparent)` 仍保留给 Linux 虚拟窗口外框/圆角用），缝隙不再依赖窗口底色。
- 验证方式：矩阵条目 `sidebar-vertical-tabs` 的 `gapColor`（修复后 == `contentSurface`，见 D-01 实测）。

### 本轮未发现新的原生壳层问题

macOS 原生红绿灯定位、窗口按钮与标题栏留白由 `design-spec.md` §4/§7.1 覆盖，本轮静态扫描与状态矩阵未发现新的原生壳层缺陷；后续新增原生壳层改动时应先补矩阵条目再改代码。
