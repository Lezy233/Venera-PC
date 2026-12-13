# Proposal

## Why

owner 反馈「阅读模式 → 跳过首页」无法选择「是」：下拉里选了「是」，界面仍回到「否」，或选完没有任何可观察效果。

现状核查结论（结构层面，根因待实施阶段确认）：

- 同一个偏好 `ReaderPreferences.showSingleImageOnFirstPage` 有**两处**用户可见控件：
  1. `lib/features/settings/reader.dart:719` 的 `SwitchSetting`「Show single image on first page」（在首页显示单张图片），只在 gallery 模式、每屏页数 > 1 时出现；
  2. `lib/features/settings/reader_mode.dart:226` 的 `_skipFirstPage` 下拉「Skip first page」（跳过首页），每屏页数 = 2 时出现，`是` 写入 `showSingleImageOnFirstPage = true`。
- `_skipFirstPage` 的写入没有走同页其它行使用的 `_setPreference`（保存键是 `preference.key`），而是自造保存键 `(cid, source, 'skipFirstPage')`，`isCurrent`/`onChanged` 与作用域捕获也和其它行不同。
- 因此「选不中」可能来自三种机制之一（写入目标与读取层不一致被旧值回弹、保存键去重导致写被丢弃、`Select` 菜单在面板内的定位异常使点击不产生选择）。必须先复现定位，再改契约，不能靠「再加一次 setState」蒙过去。

同时，同一偏好被两个语义方向相反的控件分别呈现，本身就是持续回归风险：任一处的写入都可能被另一处的读取覆盖。

## What Changes

- 「跳过首页」SHALL 可以在「是 / 否」之间切换，选择后控件立即回显所选值，不需要重开页面。
- 选择 SHALL 写入与同类阅读模式设置相同的层与保存通道（默认 / 此设备 / 此漫画 / 当前选中的阅读方案），读取与写入 MUST 使用同一作用域解析；重进页面、切换方案、重启应用后 MUST 保持所选值。
- 选择 SHALL 对阅读器首屏布局产生可观察效果（双页模式下首页是否单独成屏），避免「选了但看不出区别」。
- 同一偏好 MUST 只由一个用户可见控件表达；若保留 gallery 模式下的旧开关，两者 MUST NOT 各自写入同一 key 造成回弹，须合并或明确单一入口。
- 保留既有可见性条件：仅在每屏页数 = 2 时提供该控件（单页模式下不显示不视为缺陷）。
- 新增真实控件回归：打开阅读模式设置 → 点下拉 → 选「是」→ 断言控件显示「是」且偏好已写入 → 重进/重启仍为「是」；并覆盖有阅读方案与漫画作用域两种情形。

## Capabilities

### New Capabilities

- `reader/first-page-setting`: 规定「跳过首页 / 首页单张」偏好的控件契约：可选、可持久、读写同层、单一入口、与阅读器首屏行为一致。

### Modified Capabilities

无。`settings/reader-scope-model` 的作用域选择器与 `reader/mode-presets` 的方案 CRUD/绑定语义不变；本 change 只保证该偏好正确参与这些既有机制。

## Impact

- 影响 `lib/features/settings/reader_mode.dart`（`_skipFirstPage` 改为复用统一写入路径）、`lib/features/settings/reader.dart`（旧开关的合并/保留决策）、必要时 `lib/foundation/reader_preferences.dart`（若确认 key 或默认值需要调整）。
- 测试影响：`test/features/settings/reader_settings_persistence_test.dart`、`test/features/settings/reader_presets_test.dart`、`test/features/reader/` 下与 `singleImageOnFirstPage` 相关的既有用例。
- 文案：复用既有 `Skip first page`（zh_CN「跳过首页」/zh_TW「跳過首頁」）、`Yes`/`No`；若合并旧开关需要调整文案，必须同时补 zh_CN/zh_TW。
- 不改 `pubspec.yaml`/`pubspec.lock`；不改阅读器分页算法本身（`ReaderPageLayout`）除非修复语义所必需且经 owner 确认。

## Out of Scope

- 不新增「真正跳过第 1 张图」的新阅读行为：本次语义沿用现有实现（该值控制首页是否单独成屏），先把它做成可选、可持久、可解释；若 owner 验收时确认想要「跳过第 1 张图」，另立 change。
- 不重构阅读设置的整体分组与作用域模型。
- 不改阅读方案 CRUD、排序与绑定。
