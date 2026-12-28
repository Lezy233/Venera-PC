# Design

## Decisions

### D1. 第四个按钮与几何

- `DesktopWorkspaceNavControls` 顺序：侧栏开关、后退、前进、刷新；刷新使用 `Icons.refresh`，与其它按钮同 40×36 / 18px / 居中中心线 / tooltip「刷新 / Refresh」；无刷新处理器或刷新中显示禁用态并保持占位。
- 侧栏头部（macOS/Linux 侧边模式）与折叠悬浮胶囊共用同一组四按钮；胶囊宽度 = 4×40 + 8 = 168，`floatingNavLeadingInset` = 176；设计契约 §4 与所有 header 避让/测试按 token 自动适配。
- 顶部标签栏形态（Windows / 顶部模式）侧栏头部不存在，不新增刷新按钮；保留已有顶栏控件。

### D2. 刷新动作通道

- 在 workspace 层公开 `WorkspaceRefreshAction`（或等价 refresh scope / chrome 方法）：当前激活标签的顶层路由可注册 `Future<void> Function()? onRefresh`；路由变化/页面 dispose 时注销，只认当前顶层路由。
- `DesktopWorkspaceActions` / `DesktopChromeController` 暴露 `refresh` 与 `canRefresh`；`DesktopWorkspaceState.refresh()` 调用当前处理器，刷新中再次调用忽略。
- `LoadingState` 页面默认实现刷新：重新走加载流程（`retry()` 或等价方法）并显示该页面现有 `buildLoading()` 帧；不 push/pop 路由、不清空前进栈、不关闭标签。
- 阅读器非沉浸且侧栏可见时刷新当前章节（重新加载当前章节数据/图片，保持当前页码策略按阅读器既有重载逻辑）；设置固定页无处理器时禁用。
- 刷新不得写入工作区快照导致标签/路由变化；刷新失败沿用页面既有错误态/重试 UI。

### D3. 兼容与测试

- 所有以硬编码 128/136 断言胶囊/避让的测试改为 token 或 168/176；窄容器收敛（E-17）保留。
- 现有页面测试补刷新回调断言：触发后数据重新加载、路由栈不变；无处理器时按钮禁用；胶囊/头部四按钮几何一致。

## Risks

- 触及大量几何断言与阅读器/页面状态，建议分两张卡：UI+通道与 LoadingState 页面先落地，再做阅读器与其余页面/全量回归。
- 刷新进行中与页面自动重试并发需保持幂等；使用单一 in-flight 标记。
