# Proposal

## Why

owner 2026-12-27 指出多处设计不一致，并希望建立系统性发现机制而不是靠肉眼偶遇：
- 漫画详情加载占位满宽，加载完成才变为 960 居中列，出现布局跳变；
- 深色模式下悬浮侧栏面板外一圈露出近纯黑背景，与内容区底色割裂；
- 拖动竖向标签时代理层是默认矩形 Material，不是超椭圆；暗色下 Tooltip 仍是默认亮色。

单点修补不够，需要把设计规则变成可测试的不变式、静态门禁和可复现的截图/几何审计。

## What Changes

- 新增 `design-system/design-consistency` 规格：加载/错误/完成态共享布局帧、壳层背景连续、拖拽代理与 Tooltip/浮层表面使用统一 token/超椭圆、仓库提供设计一致性审计工具与静态门禁。
- 修复已确认的三个缺陷：
  1. `ComicPage` 等异步页面的 loading/error 与 loaded 共用 960 居中内容列，不再水平跳变；
  2. workspace/shell 根容器在浅/深主题下绘制连续背景，侧栏面板 inset 缝隙不再露出透明/纯黑窗口底；
  3. 竖向标签拖拽代理与 Tooltip 使用超椭圆/壳层表面 token，暗色下不再是矩形/白底。
- 建立审计基础：静态扫描测试（原始圆角/默认 Material 代理或 elevation/裸颜色，带例外白名单）+ 设计审计工单清单（`doc/design-audit-2026-12-27.md`）+ 状态矩阵截图/几何测试入口，后续新页面/组件按清单纳入。

## Capabilities

### New Capabilities

- `design-system/design-consistency`：布局帧一致、背景连续、拖拽/浮层表面一致、审计工具与门禁。

### Modified Capabilities

- `design-system/desktop-shell`：宽屏详情内容居中限宽扩展到 loading/error 状态。

## Impact

- `lib/features/comic_details/comic_page.dart`、`lib/components/bookshelf_workspace.dart`、`lib/app_shell/workspace/vertical_tab_list.dart`、`lib/main.dart`/主题 token、`lib/components/tooltip` 相关、`test/design/*`、`doc/design-audit-2026-12-27.md`。
