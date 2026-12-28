# Proposal

## Why

当前左下角设置按钮通过 `openCurrent(WorkspaceRouteRecord(kind: settings))` 把设置页 push 进当前激活标签的路由栈：打开设置会改变当前标签页面/标题/前进后退历史，设置也可被写入工作区现场；同时底部设置按钮是带文字的 `TextButton.icon`，与侧栏其它方形图标入口不一致。

owner 2026-12-27 要求：设置作为固定的页面，仅由左下角设置按钮进入；设置按钮 UI 与侧栏其它按钮一致。

## What Changes

- 设置成为工作区级固定页面（`settingsOpen` 固定层），不再作为任何标签的路由入栈；当前标签路由栈/标题/前进后退历史/工作区持久化保持原样，标签页面保持挂载。
- 点击任意标签或固定入口离开设置并回到该标签原页面；再次点击设置按钮保持打开不重复入栈；工作区返回在设置固定页且无更深设置面板时关闭固定页回到原标签。
- 旧工作区记录里的 `settings` 路由恢复时丢弃并回退到该标签最近可恢复父页。
- 侧栏左下角设置按钮改为与顶部固定入口一致的方形 icon 按钮（同命中区/图标尺寸/颜色/hover/focus，去掉文字，保留 tooltip），设置固定页打开时显示选中态。
- 既有菜单 `Settings…` 与 `app.openSettings` 快捷键走同一固定页入口。

## Capabilities

### New Capabilities

- `workspace/fixed-settings`：设置固定页与侧栏设置入口外观。

### Modified Capabilities

- `workspace/vertical-tabs`：底部设置按钮行为与外观同步。

## Impact

- `lib/app_shell/workspace/desktop_workspace.dart`、`lib/app_shell/workspace/vertical_tab_list.dart`、`lib/app_shell/main_page.dart`、设置/工作区恢复相关测试。
