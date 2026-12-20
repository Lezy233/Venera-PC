# Proposal

## Why

owner 2026-12-20 决定：将应用默认「标签栏位置」从「顶部」改为「侧边」，推荐用户默认使用纵向标签栏（竖向固定入口 + 标签列表）。已有用户显式保存的偏好（含「顶部」）MUST 继续按存储值生效。

## What Changes

- `WorkspacePreferences.tabBarPosition` 默认值改为 `side`；缺失或非法值回退 `side`（不再回退 `top`）。
- 首次启动/无偏好用户默认进入侧边标签栏形态；已有存储 `top` 的用户保持不变。
- 同步修改 `workspace/vertical-tabs` 正式规格中的默认与回退描述，并更新所有假设默认顶部的测试（需要顶部的测试显式写入偏好）。

## Capabilities

### Modified Capabilities

- `workspace/vertical-tabs`：标签栏位置偏好默认「侧边」，缺失/非法回退「侧边」；首次启动默认侧边形态。

## Impact

- `lib/foundation/application_preferences.dart`、`lib/app_shell/workspace/desktop_workspace.dart` 默认初值；相关 `test/app_shell`、`test/features/settings` 及应用偏好测试。
