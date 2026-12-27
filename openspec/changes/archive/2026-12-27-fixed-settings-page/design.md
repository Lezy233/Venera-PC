# Design

## Decisions

### D1. 工作区级固定层，而不是特殊标签

- `DesktopWorkspaceState` 增加 `bool _settingsOpen`（不进入 `WorkspaceRecord`，不持久化）。
- 内容区在标签栈之上渲染 `SettingsPage` 固定层；底层激活标签的 `Navigator`/页面保持挂载和现场，只被覆盖不可交互。
- `openSettings`（按钮/菜单/快捷键）设 `_settingsOpen = true`；已打开时保持打开（无重复入栈）。
- 点击标签/固定入口/新建标签/导航：`_settingsOpen = false` 并执行原本切换，底层页面现场不变。
- `DesktopWorkspaceState.back()`：设置固定页打开且无模块级对话框/面板时先关闭固定页（返回原标签页面），不向标签栈 pop；此行为只对壳层返回，不侵入 SettingsPage 内部浮动面板的 Esc/关闭。
- 切回顶部标签栏形态时设置固定页同样适用；标题不显示为标签。

### D2. 旧记录兼容

- `WorkspacePageKind.settings` 保留解析兼容，但恢复标签路由时丢弃 `settings` 条目，回退到最近可恢复父页；若整条路由栈只剩 settings 则回退到 favorites 根页。
- 现存的 `_showSettings` push 路径全部移除；`openCurrent(settings)` 不再使用。

### D3. 设置按钮外观

- 底部按钮改为 icon-only `IconButton`（与固定入口共用样式常量：命中区/图标尺寸/颜色/hover 反馈），无文字 label，保留 Tooltip「设置」。
- 固定页打开时按钮显示选中底色（与侧栏选中态同 token），键盘可聚焦激活。

### D4. 入口一致性

- `DesktopChromeController.openSettingsAction`、菜单 `Settings…`、全局快捷键均调用同一工作区固定页入口；移动端或 `MainPage` 非桌面路径不受影响。

## Risks

- 组件测试大量断言设置作为路由推入/返回；需按新契约更新并保留既有页面现场测试。
- 若设置页打开时切换标签，需确保底层标签页面没有被重建或丢失滚动/输入状态。
