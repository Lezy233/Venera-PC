# Design

## 1. 证据链（2026-12-13）

| 环节 | 位置 | 现象 |
|---|---|---|
| 侧栏压栈 | `lib/features/reader/settings_panel.dart:38`（`SideBarRoute`，PopupRoute） | reader 页 binding 被置 `active=false` |
| observer 判定 | `lib/app_shell/workspace/desktop_workspace.dart:665-668, 689-696, 738-745` | 任何 PopupRoute 都让整个 tab 的 binding 失活 |
| 失活后的动作 | `lib/features/reader/reader_page.dart:223` | `imageWork.holdForExit()` |
| work 准入 | `lib/foundation/image_work.dart:42` | `_holds` 非空 → `start()` 返回 null |
| 写入入口 | `lib/components/settings_save_state.dart:136-137` | `task == null` → `return false`，无日志无提示 |
| 为什么全局设置正常 | `lib/features/settings/...` | 没有 `SettingsSaveScope`，`_work == null`，不过门 |
| 为什么测试没抓到 | `test/features/reader/quick_settings_panel_test.dart:76` | 用裸 `ImageWork`，没有 hold |

owner 复现确认：阅读页快捷设置全部失效，全局设置正常。

## 2. 候选方案

### 方案 A：浮层不构成「失活」

让 `_WorkspaceObserver` 对 `PopupRoute`（`SideBarRoute`、对话框）不再把宿主页 binding 置 `active=false`，因为页面仍然可见。

- 优点：语义正确——「被浮层盖住」不等于「页面不活跃」；一处修好，所有依赖 `active` 的能力同时恢复。
- 风险：`active` 还被别的系统用来做别的事（焦点、快捷键捕获、自动阅读），改动面可能外溢；需要逐一核对 `active=false` 的语义使用者。

### 方案 B：设置写入使用独立、不被 hold 的 work（推荐）

`SettingsSaveScope` 给阅读器设置一个专用的 work（或 `work: null`），使其不受 image work 的 hold 影响。

- 优点：改动局限在 `settings_panel.dart` + `SettingsSaveScope` 的使用处；不触碰 `active` 的全局语义；退出时序零影响。
- 风险：失去「退出前等待设置写完」的保护——需要确认设置写入本身很快、且 `_pending` 已被 `SettingsSaveState` 管理（它有自己的 `savingSettings` 门与 pop guard），足以保证「设置写完再退出」。

### 方案 C：`saveSetting` 对设置类写入放宽 work 门控

- 缺点：把语义塞进通用层，后面谁调用都得重新判断；不推荐。

## 3. 决策

采用 **方案 B**，并把「静默失败」补成可见反馈作为附加要求（写不进去至少要说一声）。

## 4. 实现要点

1. `settings_panel.dart` 给 `ReaderQuickSettingsPanel` 与「全部设置」两处 `SettingsSaveScope` 传入**同一个**不随 hold 失效的 work（或 null），保持两处行为一致。
2. 保留 `SettingsSaveState` 的 `savingSettings` + pop guard，保证设置未写完时不会被退出流程跳过。
3. `saveSetting` 在 `acceptsSettingsChanges == false` 或 work 拒绝时，MUST 给出可见提示（复用 `context.showMessage`）而不是静默 false；提示文案若新增，同时补 zh_CN/zh_TW。
4. `ImageWork` 的 hold 语义不变，不修改 `image_work.dart`。

## 5. 测试策略

- **主回归**：构造「侧栏已压栈 + reader work 处于 held」状态，调用快捷设置的写入，断言：
  - 值真的落盘（读回相等）；
  - 控件回显更新（`Select.current` 或 `SwitchListTile.value`）；
  - 无异常、无静默 false。
- **同一路径两处**：快捷面板与「全部设置」各一条。
- **负向**：`acceptsSettingsChanges == false` 时给出可见提示（断言 handler 收到消息）。
- **保护回归**：`reader_presets_test`、`reader_settings_persistence_test`、`reader_skip_first_page_matrix_test`、`quick_settings_panel_test` 全绿。

## 6. 风险

- 退出时序：不传 held work 后，退出前不再等待设置写入。缓解：`SettingsSaveState` 的 `savingSettings` 已参与 pop guard；再补一条「写入进行中退出」的用例。
- `active` 语义若在别处复用，方案 B 不动它反而更安全；但要在 delivery 里记明「A 方案未采用及原因」。
