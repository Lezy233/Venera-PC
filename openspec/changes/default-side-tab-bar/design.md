# Design

## Decisions

### D1. 只改默认与回退值

- `ChoicePreference('workspaceTabBarPosition', 'side', ['top', 'side'])`；缺失/非法读取结果回退 `side`。
- `DesktopWorkspaceState._tabBarPosition` 初值改为 `WorkspacePreferences.tabBarPositionSide`（实际 init 读取偏好）。
- 已持久化 `top` 的用户不受影响；切换逻辑、竖向列表行为、平台顶栏适配均不变。

### D2. 测试适配

- 所有依赖“默认顶部”的既有测试 MUST 显式设置 `workspaceTabBarPosition = 'top'`（或等价偏好写入）再验证顶部行为；针对默认值的测试改为断言默认侧边。
- 偏好读写的缺省/非法回退测试更新为 `side`。

## Risks

- 广泛测试假设默认 top，可能有一批测试需要显式设置偏好；执行者应跑全量并逐项更新，不删除行为断言。
