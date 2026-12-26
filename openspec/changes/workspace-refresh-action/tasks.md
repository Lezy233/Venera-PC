# Tasks

> 分支：`ui/desktop-defaults-refactor`（保留历史，不 merge/push）。每卡完成后提交 commit 并勾选对应任务。

## 1. 导航几何与刷新入口

- [x] 1.1 tokens 更新 `floatingNavWidth=168`、`floatingNavLeadingInset=176`；`DesktopWorkspaceNavControls` 增加第四个「刷新」按钮（同 40×36/18px/中心线/tooltip/禁用态）；侧栏头部与悬浮胶囊同步四按钮；更新 design-spec 契约中胶囊宽度/避让与按钮数量描述，及受影响头部避让/阅读器/自定义左栏/几何测试。补刷新按钮几何与禁用态测试。
  - 备注（T7:B）：`floatingNavWidth = navControlWidth*4 + xs*2 = 168`、`floatingNavLeadingInset = 176`，窄容器收敛（E-17 `FloatingNavLeadingYield`）保留；`DesktopWorkspaceNavControls` 四键顺序侧栏开关/后退/前进/刷新（`Icons.refresh`，tooltip「刷新 / Refresh」，禁用态 `disabledForeground` 且占位），新增 `onRefresh`/`refreshEnabled`（默认禁用）占位接口 —— 刷新处理器注册与 `DesktopWorkspaceActions.refresh`/`canRefresh` 由 1.2/1.3 接入；侧栏头部（`sidebar-header-refresh`）与折叠胶囊（`floating-nav-refresh`）都渲染四按钮，顶部标签栏/Windows 顶栏不新增刷新键，macOS 原生红绿灯 slot 仍从面板内 80 起；`Refresh` 在 `assets/translation.json` 的 zh_CN/zh_TW 已存在（刷新）。macOS 侧栏头部四键 + 80 槽位需要 240 宽面板，`AppSizes.bookshelfWidth` 224→256（面板四面 8 内嵌后正好 240）避免头部 32px 溢出。design-spec.md 未改（契约 §4 已写 168/176；其 §2.7 token 表与 E-17 例外行的 128/136 旧数字与 D1 一致，留待契约收口卡统一）。
- [ ] 1.2 工作区刷新动作通道：激活标签顶层路由注册/注销刷新处理器，`DesktopWorkspaceActions`/`DesktopChromeController` 暴露 `refresh`/`canRefresh`，刷新中重复调用忽略；`LoadingState` 系列页面（主页、收藏、发现、分类、搜索结果、聚合搜索、漫画详情等）实现重新加载且不改路由栈/标签现场；补刷新行为/禁用/重复触发测试。`assets/translation.json` 补 `Refresh`（zh_CN/zh_TW）。
- [ ] 1.3 阅读器与其余页面刷新语义：非沉浸阅读器的刷新重新加载当前章节，设置固定页/无处理器页面禁用；覆盖集成测试与侧栏折叠胶囊下刷新键可用性。
- [ ] 1.4 验证：`fvm flutter analyze --no-pub --fatal-infos --fatal-warnings` 0；改动文件 format；全量 `tool/test.sh` 0 失败；`openspec validate workspace-refresh-action --strict` 通过。
