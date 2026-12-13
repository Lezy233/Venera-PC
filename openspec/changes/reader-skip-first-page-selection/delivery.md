# Delivery — reader-skip-first-page-selection

## 1. 现状、复现记录与根因证据

### 1.1 现状（实施前）

- `lib/features/settings/reader_mode.dart:226` 的 `_skipFirstPage`：由 `lib/features/settings/reader_mode.dart:314`（无漫画上下文）及 `:393-394`（漫画上下文）在每屏页数等于 2 时渲染。`Select.current` 在 `:235` 通过 `ReaderPreferenceStore.read(ReaderPreferences.showSingleImageOnFirstPage)` 读取；`onTap` 在 `:256` 以 `(cid, source, 'skipFirstPage')` 调用 `saveSetting`，并在 `:263` 通过 `ReaderPreferenceStore.write` 写偏好。
- `lib/features/settings/reader.dart:711-726` 的 Layout 段：旧 `SliverAnimatedVisibility` 仅在 gallery 模式且横屏或竖屏每屏页数大于 1 时显示；其中 `:718-725` 的 `SwitchSetting.reader` 通过统一设置组件写 `ReaderPreferences.showSingleImageOnFirstPage`，`onChanged` 回传 `showSingleImageOnFirstPage`。
- 两个入口最终写相同偏好 key，但保存去重身份分别为 `_skipFirstPage` 的 `(cid, source, 'skipFirstPage')` 与其它同页偏好及旧开关使用的 `showSingleImageOnFirstPage` / 统一组件通道。

### 1.2 三种情形的真实控件复现

实施前新增 `test/features/settings/reader_first_page_setting_test.dart`，均通过真实 `Select` 点击菜单项「Yes」，没有直接调用 `onTap`。命令：

```sh
flutter test --no-pub test/features/settings/reader_first_page_setting_test.dart --reporter expanded
```

结果为 **4 passed / 0 failed / 0 skipped**。三种要求的情形均未复现「选不中」：

| 情形与快照 | 下拉回显 | `appdata.settings` 对应层 | `ReaderPreferenceStore.read` |
|---|---|---|---|
| 无方案；global；每屏横/竖均 2；默认 `waterfallTopToBottom` | `Yes` | 根层 `settings['showSingleImageOnFirstPage'] == true` | `true` |
| 选中方案 `Double page`；global；每屏横/竖均 2；方案初始值 `false` | `Yes` | 原方案同 id 的 `values['showSingleImageOnFirstPage'] == true` | `true` |
| 无方案；comic=`book@local`；每屏横/竖均 2；默认 `waterfallTopToBottom` | `Yes` | `comicSpecificSettings['book@local']['showSingleImageOnFirstPage'] == true` | `true` |

额外真实宿主路径：375×700、gallery=`galleryRightToLeft`、完整 `ReaderSettings` 内滚动至控件后点击「Yes」，回显、根层原始值与解析值也均为 Yes / `true` / `true`。以上全部是修改实现前的结果，因此当前测试路径没有失败情形。

### 1.3 根因逐项判定

- **写入被回弹：不成立（当前实测路径）。** 三类用例均在菜单选择后等待真实 `appdata.saveData(false)` 和界面刷新完成；`Select.current` 保持 `Yes`，没有回到 `No`。raw 与 resolved 同时为 `true`，排除“只改了显示、未写值”和“写值后一次刷新回弹”。额外完整 `ReaderSettings` 宿主也通过。
- **保存键与去重导致写丢失：不成立（当前实测路径）；键不一致本身成立。** `_skipFirstPage` 的确使用 `(cid, source, 'skipFirstPage')`，而 `_setPreference` 使用 `preference.key`；`SettingsSaveState.saveSetting` 以该 key 维护 `_latest[key]`。但上述每条真实点击均完成对应层写入，没有写被丢弃；不同 key 不会让同一次保存的 `isCurrent` 因 key 不同而失效。该不一致仍是契约风险，但没有证据把它认定为本次“选不中”的根因。
- **`Select` 菜单定位 / 点击命中：不成立（当前实测路径）。** 四条用例都实际打开 `showMenu` 并点击 `PopupMenuItem` 的 Yes；包括 375 宽、滚动容器内的完整设置宿主，均触发保存并回显。Flutter 3.47.7 的 `_PopupMenuRouteLayout.getPositionForChild` 使用 `position.top` 为菜单 y，并由 `_fitInsideScreen` 夹入视口；`RelativeRect.bottom` 是相对容器底部的 inset，不能仅凭数值 `bottom < top` 判定矩形无效。未观察到菜单不出现在视口或点击无回调。
- **层遮蔽：不成立（当前实测路径）。** global、选中的 global 方案、comic 三种情形中，控件读取与保存都使用由相同 comic/source/scope 捕获的 `ReaderPreferenceStore`；写后对应层 raw 与相同 scope 的 resolved 都是 `true`，方案 id 也保持不变。没有出现写到 A 层却从 B 层读到旧值。

**结论：未能复现，四条候选机制均没有被证据确认为根因。** 按 tasks 1.4 停止在实现前，不以统一 key 或额外 `setState` 猜测性修改代码。

### 1.4 复现前置与向 owner 索取的信息

本机已尝试的完整操作路径与设置快照如下：

1. **无方案**：重置阅读默认值，横/竖每屏页数均为 2，`readerMode=waterfallTopToBottom`，方案列表/选择/绑定均为空；pump `ReaderModeSettings(scope: global)` → 点 `Skip first page` → 点 `Yes` → 等待真实持久化与刷新。
2. **有方案**：在上述 false 快照创建方案 **`Double page`**，重新应用并保持同一方案 id → pump 同一控件 → 点 `Skip first page` → 点 `Yes` → 等待真实持久化与刷新。
3. **漫画作用域**：无选中方案，`comicId=book`、`sourceKey=local`、`scope=comic`，横/竖每屏页数均为 2 → pump 漫画版控件 → 点 `Skip first page` → 点 `Yes` → 等待真实持久化与刷新。
4. **额外完整宿主**：375×700，`readerMode=galleryRightToLeft`，完整 `ReaderSettings` → 滚动到 `Skip first page` → 点 `Yes`。

四条路径均未复现。**需要 owner 提供一次从打开阅读模式设置到选择「是」后的录屏或精确步骤**，并注明：方案名及是否在设每屏 2 页前已选中、默认/此设备/此漫画作用域、横屏或竖屏、每屏页数、具体阅读模式、是否先操作过「Show single image on first page」旧开关，以及选择后是否出现保存失败提示。收到能区分上述已通过路径的步骤前，不进入 2.x 实现。

## 2. 改动文件与改法

待实现后补记。

## 3. 验证命令与计数

待回归后补记。

## 4. 语义说明

「是」对应 `showSingleImageOnFirstPage = true`，即 `ReaderPageLayout` 将首页单独成屏，后续图片再按每屏页数配对；「否」对应 `false`，首页直接与后续图片配对。本 change 不实现「真正跳过第 1 张图」。若 owner 认为标签与该行为不符，需另立 change 调整文案或行为。

## 4.1 文案复核（2026-12-13）

按 `assets/translation.json` 逐语言核对，三个词条在 zh_CN 与 zh_TW 均已存在，本次**新增 key 为 0**：

| key | zh_CN | zh_TW |
|---|---|---|
| `Skip first page` | 跳过首页 | 跳過首頁 |
| `Yes` | 是 | 是 |
| `No` | 否 | 否 |

## 5. 局限与待 owner 验收

真实应用内入口走查、真实进程重启及方案切换由 owner 按 tasks 5.1–5.2 验收；自动化仅覆盖真实 Flutter 控件与持久化重启等价路径。

## 6. 实施与门禁（2026-12-13/14）

**改动文件**

| 文件 | 内容 |
|---|---|
| `lib/features/settings/reader_mode.dart` | §2.1 复用 `_setPreference`（删自造键 `'skipFirstPage'` 与手写 scope/isCurrent）；§2.3 显示条件由「每屏页数 == 2」放宽为「任一方向 > 1」；读写作用域统一到 `_writeScope`（修复「全部设置」里选了不生效） |
| `lib/features/settings/reader.dart` | §2.3 删除旧的 `SwitchSetting.reader`（与阅读模式设置写同一偏好） |
| `test/features/settings/reader_skip_first_page_matrix_test.dart` | §3.1–3.4 新增 8 条：真实控件双向回显与持久值、global/device/comic 三层回环、阅读方案写入后重放保持、重建 store 等价、ReaderPageLayout 联动 |
| `assets/translation.json` | 未改（新增 key = 0，见 §4.1） |

**命令与计数**

- `fvm flutter analyze --fatal-infos --fatal-warnings` → **No issues found（0 项）**
- `test/features/settings/reader_skip_first_page_matrix_test.dart` → **8 通过 / 0 失败 / 0 跳过**
- `reader_first_page_setting_test.dart` + `reader_presets_test.dart` + `reader_settings_persistence_test.dart` → **26 通过 / 0 失败**
- `test/features/reader/` 保护回归（含 `page_layout`、`gallery_*`、`automatic_reader_mode`、`reader_exit_integration`）→ **254 通过 / 0 失败 / 23 跳过**（skip 全部来自既有的 `!Platform.isWindows` 门控，非新增）
- `git diff --check` 干净；`pubspec.lock` 零差异

**修复的额外缺陷（owner 实机发现）**

「阅读页 → 设置 → 全部设置 → 跳过首页」选「是/否」不生效：该行读 `_thumbnailScope`（漫画层），而 `_setPreference` 写入方案捕获后的 scope，两者在 reader 路径必然不一致。已改为读写同源（`_writeScope`）。

**未完成**

- §2.2（`Select` 菜单 `RelativeRect`）保持未勾：1.3 判定「未能复现」，按 change 契约不得凭猜测改代码。
- §5.1/§5.2 待 owner 在 macOS 复验（每屏 2 页 →「跳过首页」选「是」→ 首屏变化 / 重开回显 / 重启保持 / 切方案不串）。
- §4.3 即本节。
