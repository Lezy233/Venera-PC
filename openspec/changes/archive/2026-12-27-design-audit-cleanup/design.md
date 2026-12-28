# Design

## Decisions

### D1. 圆角与自绘路径

- A-01 键位胶囊改 `appSurface`（ShapeDecoration + 超椭圆）。
- A-02 章节滑动指示器、A-03 滚动指示器自绘改为超椭圆路径：在 `lib/design_system/shapes.dart` 提供可复用的超椭圆 Path 辅助（由 `appSuperellipse(...).getOuterPath(rect)` 或等价连续角路径生成），CustomPainter 用 `canvas.drawPath`，不再用 `RRect`/`arcToPoint`；保留进度宽度与胶囊端头语义。
- A-04 收藏搜索输入框 `OutlineInputBorder` 保留（E-14 无超椭圆 API），半径从 off-scale 6 换到 `AppRadius.md`(8) 或现有输入框统一尺度并同步 E-14 说明。
- A-05 归档下载 `ExpansionTile.shape/collapsedShape` 改 `appSuperellipse(...)`（ShapeBorder），移除 `RoundedRectangleBorder`。
- A-08 详情 Shimmer 高亮/底色改当前主题 `ColorScheme` 角色（light/dark 自适应，不再 `Colors.grey.shade700/Colors.white`）。

### D2. 阴影与裸色

- A-06：`Material(elevation: 8/2)`、`PhysicalModel(elevation: 6)`、条件 elevation（appbar/chapter_navigation_button）迁移：真正浮起的表面改 `Material(elevation: 0)` + `appSurface(..., shadows: AppShadows.floating(scheme))`（或 `DecoratedBox` 包超椭圆）；滚动条/滚动状态改 1px `shellBorder` 或专用边框，不再用 elevation；`gesture.dart` 既有 `PhysicalShape + appShapeClipper` hover 浮起保留（已是超椭圆）。
- A-10：主题语义可表达的统一迁移：
  * 对话框/面板/遮罩 `Colors.black54` → `Theme.of(context).colorScheme.scrim.withValues(alpha: 0.54)`（或 `DialogTheme.barrierColor` 回退用 `colorScheme.scrim`），E-07 面板遮罩同步迁移后删除 E-07 的黑色依赖；
  * 按钮/浮层阴影 `Colors.black` → `colorScheme.shadow`；白色分隔高光 `Colors.white.withAlpha(50)` → 主题描边/高光 token；
  * hover 压暗 `Color.lerp(..., Colors.black, ...)` → 用 `colorScheme.shadow` 或 `Color.lerp` 到 `scheme.scrim`；日志级别徽标文字改用 `onError/onErrorContainer/onPrimaryContainer`；第三方代理阴影 `Colors.black12` → `colorScheme.shadow.withValues(alpha: …)`；
  * **例外 E-18**：`lib/features/reader/eink_refresh.dart` 的纯黑/纯白是墨水屏全刷硬件语义；
  * **例外 E-19**：`lib/features/comic_tile.dart` 封面图之上角标/文字用纯白/黑保证任意图片可读。
  * `design-spec.md` §8 增 E-18/E-19，扫描白名单只保留这两处（加超椭圆入参类既有白名单）。

### D3. 其余拖拽代理 A-09

- 将 `vertical_tab_list.dart` 的 `_tabDragProxy` 抽为共享 widget/函数（如 `lib/design_system/drag_proxy.dart` 或 `shapes.dart` 内 `appDragProxy`，不得触发静态门禁；新文件需按 CI 架构基线登记），参数化横向留白/圆角，保留 `contentSurfaceRaised + shellBorder + AppShadows.floating` 超椭圆浮起表面。
- 应用到 `workspace_tab_strip.dart`（横向标签条）、`folder_order_dialog.dart`（收藏文件夹排序）、`reader_presets.dart`（阅读方案排序）；移除三条 `reorderable_missing_proxy_decorator` 白名单；为三处补代理形状/表面断言（可扩审计矩阵 manifest）。

### D4. 门禁与清单收口

- `test/design/design_consistency_rules.dart` 只保留设计例外 E-05/E-13/E-14/E-18/E-19、超椭圆入参、第三方锁定 API 等合法项；A-01–A-10 对应白名单全部删除，过期测试防止残留。
- `doc/design-audit-2026-12-27.md` 更新 A-01–A-10 状态为已修/已登记例外，记录验证方式与矩阵结果（新增 A-09 代理条目若添加）；重新跑 `test/design` 与全量测试。

## Risks

- 阴影迁移可能改变菜单/Toast/亮度面板视觉层次；用 AppShadows.floating 保持轻阴影但去掉 Material elevation 的 surfaceTint/自动染色。
- 自绘超椭圆路径需在窄/宽尺寸下保持胶囊端头形状；为 A-02/A-03 补 painter 路径/绘制测试。
- 裸色批量迁移涉及多个对话框，注意 `Theme.of` 上下文可用性；保持原有 alpha/可读性。
