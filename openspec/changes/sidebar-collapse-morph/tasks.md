# Tasks

> 分支：`ui/desktop-defaults-refactor`（保留历史，不 merge/push）。每卡完成后提交 commit 并勾选对应任务。

## 1. 侧栏形变过渡

- [x] 1.1 实现 morph 过渡层核心：面板表面矩形（`sm` 边距，宽 240→168、高 窗高−16→36）、超椭圆半径（`AppRadius.lg`→胶囊半高）、底色（`contentSurfaceRaised`→`contentSurfaceHigh`）、边框/阴影按 `_sidebarReveal` 250ms easeOutCubic 插值；完整侧栏内容快速淡出+裁切+禁用交互；过渡期间只渲染一份 `DesktopWorkspaceNavControls`，x 由面板内 80 插值到胶囊内 4（窗口 x 88→12），y 中心 26；固定侧栏折叠/展开与紧凑覆盖层开关接入；动画中可反向中断；`disableAnimationsOf` 零时长直达；终点与稳态侧栏/胶囊几何一致无跳帧。补几何采样/反转/单份控件/减少动画测试。
  - T9:A 备注（2026-12-28）：已完成 morph 层核心（`sidebar-morph-panel` / `sidebar-morph-controls`）、固定侧栏与紧凑覆盖层开关/Esc 接入、中途反向、`disableAnimationsOf` 零时长直达与终点零跳帧 handoff，并新增 `test/app_shell/bookshelf_sidebar_morph_test.dart`（macOS 展开槽 x=80/窗口 x=88，Linux 无圆点按 `DesktopSidebarHeader` 实际 x=8/窗口 x=16 起算以保证两端零跳帧）。头部避让联动、红绿灯时序与悬停预览 morph 留待 1.2（T9:B）。
- [ ] 1.2 联动收口：`FloatingNavScope` 暴露胶囊显现进度，页面头部 leading 避让（176）与 `panelTopInsetOf` 随 morph 连续插值、不瞬跳，保持水平重叠逻辑；morph 期间 macOS 自绘红绿灯按前 30% 淡出/展开后 30% 淡入，原生命中层期间隐藏并在稳态恢复；悬停预览复用同一 morph 并加指针滞回；焦点/语义/命中在过渡与终点正确；更新受影响的浮动导航/阅读器/设置/收藏/预览测试。
- [ ] 1.3 验证：`fvm flutter analyze --no-pub --fatal-infos --fatal-warnings` 0；改动文件 format；相关测试 + 全量 `tool/test.sh` 0 失败；`openspec validate sidebar-collapse-morph --strict` 通过；更新 design-spec v0.17 与必要审计/矩阵条目。
