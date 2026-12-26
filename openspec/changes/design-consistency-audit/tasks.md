# Tasks

> 分支：`ui/desktop-defaults-refactor`（保留历史，不 merge/push）。每卡完成后提交 commit 并勾选对应任务。

## 1. 审计基础与已知缺陷

- [x] 1.1 建立设计一致性审计基础：静态扫描测试（原始圆角/默认代理与 elevation/裸颜色，带显式白名单）、`doc/design-audit-2026-12-27.md` 缺陷清单（按背景层级/默认样式漏网/异步布局跳变/原生壳层分类）、状态矩阵渲染/几何测试入口（light/dark × compact/wide × loading/loaded，支持输出 PNG 供审计）；先把现有深色侧栏缝隙、详情加载跳变、拖拽代理矩形、暗色白色 Tooltip 登记为已发现项。
  - T7:D 完成（commit 见交付摘要）：`test/design/design_consistency_scanner.dart` + `design_consistency_rules.dart` + `design_consistency_scan_test.dart`（7 条行规则 + 4 条整调用规则，既有 89 处匹配全部登记白名单并写明原因，新增/超额即失败，过期白名单也会失败）；`test/design/design_audit_harness.dart` + `design_audit_manifest.dart` + `design_audit_matrix_test.dart`（4 个条目 × light/dark × 视口 × 状态，默认几何/颜色/形状断言，`DESIGN_AUDIT_OUT=build/design_audit` 输出 PNG + `report.md` + `manifest.json`）；`doc/design-audit-2026-12-27.md` 登记 D-01/D-02/D-03/D-04 与审计中发现的 A-01…A-10、N-01（只登记不返工）。1.2–1.4 的产品缺陷仍待 T7:E 修复。
- [ ] 1.2 修复漫画详情 loading/error/loaded 布局帧不一致：loading 占位与 error 与 loaded 共用 960 居中内容列（`detailsContentHorizontalInset`/共享 frame），宽窄视口不跳变；补几何测试（1200/1400 宽 loading 内容左缘/宽度 == loaded），并审计其它自定义 loading/error 页面把同类问题记入清单。
- [ ] 1.3 修复深色壳层背景割裂：workspace/shell 根绘制连续 `contentSurface` 背景，侧栏面板 8px 缝隙在 light/dark 下不露透明/近纯黑；补主题/背景断言测试与审计清单更新。
- [ ] 1.4 修复拖拽代理与 Tooltip 表面：竖向标签 `proxyDecorator` 保留超椭圆形状/表面/阴影（不再默认矩形 Material）；`TooltipTheme` 使用壳层表面 token（暗色不再白底）；审计其它拖拽/浮层代理并补测试。
- [ ] 1.5 验证：`fvm flutter analyze --no-pub --fatal-infos --fatal-warnings` 0；改动文件 format；全量 `tool/test.sh` 0 失败；`openspec validate design-consistency-audit --strict` 通过；更新审计清单与 design-spec。
