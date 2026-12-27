# Tasks

> 分支：`ui/desktop-defaults-refactor`（保留历史，不 merge/push）。每卡完成后提交 commit 并勾选对应任务。

## 1. 审计缺陷清理

- [x] 1.1 A-01/A-02/A-03/A-04/A-05/A-08：键位胶囊改 `appSurface`；章节滑动指示器与滚动指示器自绘改超椭圆路径（shapes.dart 提供 Path 辅助）；收藏搜索框 off-scale 圆角换尺度并更新 E-14；归档下载 ExpansionTile 改超椭圆 ShapeBorder；详情 Shimmer 改主题 token。移除对应白名单并补/改测试。
- [x] 1.2 A-06/A-07/A-10：非零/条件 elevation 迁移到 AppShadows.floating 或平面边框/超椭圆表面；对话框遮罩、阴影、高光、日志徽标、代理阴影等裸黑白色迁移到 ColorScheme 语义角色；墨水屏（E-18）与封面图叠加（E-19）登记进 design-spec 例外并保留白名单；移除其余白名单并补测试。
- [x] 1.3 A-09：抽共享超椭圆拖拽代理，应用到横向标签条、收藏文件夹排序、阅读模式方案三处 `ReorderableListView`；移除 3 条 `reorderable_missing_proxy_decorator` 白名单；补代理形状/表面测试（必要时扩审计矩阵 manifest）。
- [x] 1.4 收口：更新 `doc/design-audit-2026-12-27.md` A-01–A-10 状态与验证；`test/design` 全绿且白名单只剩合法例外/超椭圆入参；`fvm flutter analyze --no-pub --fatal-infos --fatal-warnings` 0；改动文件 format；全量 `tool/test.sh` 0 失败；`openspec validate design-audit-cleanup --strict` 通过。— 备注（2026-12-27）：A-01–A-10 全部已修/已登记例外（E-18/E-19），白名单 20 条/42 匹配（仅超椭圆入参、Flutter/第三方锁定 API、E-05/E-13/E-14/E-18/E-19、gesture 合法 hover）；全量 6202 通过 / 150 跳过 / 0 失败；analyze 0；`dart format` 545 文件 0 changed；`check_architecture_dependencies.py` 与 `check_structure_imports.py` clean。
