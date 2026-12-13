# 交付说明

## 1. 证据链与根因

owner 在 macOS 实机验收时报告：漫画阅读页 → 快捷设置里的**所有**设置都改不动，从该面板进入的「全部设置」同样；只有应用左下角的全局设置正常。

只读调查（`tmp/reader-settings-investigation.md`）定位到写入通道被静默掐断：

| 环节 | 位置 |
|---|---|
| 设置侧栏是 `PopupRoute`（`SideBarRoute`） | `lib/features/reader/settings_panel.dart:38` |
| 侧栏压栈 → 整个 tab 的 binding `active=false` | `lib/app_shell/workspace/desktop_workspace.dart:665-668, 689-696, 738-745` |
| 阅读页随即挂起图片工作 | `lib/features/reader/reader_page.dart:223` |
| `ImageWork.start()` 在 `_holds` 非空时返回 null | `lib/foundation/image_work.dart:42` |
| `saveSetting` 因此静默 `return false` | `lib/components/settings_save_state.dart:136-137` |
| 全局设置为什么正常 | 无 `SettingsSaveScope`，`_work == null`，不过这道门 |
| 测试为什么没抓到 | `quick_settings_panel_test.dart:76` 用的是无 hold 的裸 `ImageWork` |

## 2. 方案与改动

采用方案 B（见 design §2）：设置写入不再挂在会被挂起的图片工作上；同时把静默失败改成可见提示。

- `lib/features/reader/settings_panel.dart:30` 与 `:42`：快捷面板与「全部设置」的 `SettingsSaveScope` 都改为 `work: null`，两处一致。
- `lib/components/settings_save_state.dart`：`SettingsSaveScope.work` 改为可空；`saveSetting` 在 `acceptsSettingsChanges == false` 或 work 拒绝时通过 `context.showMessage('Setting not saved'.tl)` 给出可见提示（原为静默 `return false`）。
- `assets/translation.json`：新增 `Setting not saved` → zh_CN「设置未保存」/ zh_TW「設定未儲存」。
- `test/features/reader/quick_settings_panel_test.dart`：新增 held-work 场景用例。
- 未改动 `lib/foundation/image_work.dart`（零差异），`ImageWork` 的挂起语义保持不变；`SettingsSaveState` 的 pop guard 原样保留。

## 3. 先红后绿

- 修复前：`--plain-name "held reader work still persists a quick setting"` → `00:00 +0 -1`，失败在「值落盘」断言 `Expected: <true> Actual: <false>`。
- 修复后：同一条用例转绿。

这条用例是本次修复的唯一判据：没有它，修复效果无法证明。

## 4. 命令与计数

- `fvm flutter analyze --fatal-infos --fatal-warnings` → **No issues found（0 项）**
- `fvm flutter test --no-pub test/features/settings test/features/reader test/components/settings_save_host_test.dart test/components/settings_save_feedback_test.dart` → **1165 通过 / 0 失败 / 34 跳过**
- `git diff --check` 干净；`pubspec.yaml` / `pubspec.lock` 零差异；`lib/foundation/image_work.dart` 零差异。

## 5. 局限

- 本次修复的是「浮层打开时写入被挂起」这一条主因。调查还发现一条次级不对称：preset 写入提前 return 会绕过 comic 的 `enabled=true`，而读侧被 `enabled` 门挡住（`appdata.dart:841` / `:1014-1019`），影响 5/7 个 preset 键。本次**未处理**，已在 proposal 的 Out of Scope 登记。
- 真实退出时序（改动后立刻关窗口）由 owner 按 5.3 复验；自动化只覆盖「写入进行中 pop guard 生效」。
- 方案 A（浮层不再让宿主页失活）未采用：它会动 `active` 的全局语义，影响焦点、快捷键捕获与自动阅读，风险远大于收益；若后续出现同类问题，应优先考虑把「可见性与活跃性」拆成两个概念，而不是继续在本层打补丁。
