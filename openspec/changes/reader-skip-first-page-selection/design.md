# Design

## Context

设计契约对齐（`design-spec.md`）：只复用既有 `ListTile` + `Select` 控件与既有分组（§7.2 设置页 list-detail、§2.5 字号、§2.2 圆角），不新增颜色/尺寸字面量；不改变阅读设置页的作用域呈现规则。

偏好：`ReaderPreferences.showSingleImageOnFirstPage`（`lib/foundation/reader_preferences.dart:207`，`BoolPreference`）。

语义（`lib/features/reader/page_layout.dart`）：为 `true` 时首页单独成屏（`_ranges` 先放入 `(0,1)`，其余按每屏页数配对）；为 `false` 时从第 1 张开始直接配对。阅读器通过 `reader_page.dart` 的 `showSingleImageOnFirstPage()` 每次布局重算，方向切换后会 `remapPage` 保留当前位置。

两处 UI：

| 位置 | 控件 | 出现条件 | 写入 |
|---|---|---|---|
| `settings/reader.dart:719` | `SwitchSetting`「Show single image on first page」 | gallery 模式且每屏页数 > 1 | `SwitchSetting` 统一通道（`preference.key`） |
| `settings/reader_mode.dart:226` | `Select`「Skip first page」是/否 | 每屏页数 = 2（`_pagesPerUnit == 2`） | 自造键 `(cid, source, 'skipFirstPage')`，在 `appdata.updateSettings` 草稿上写同一偏好 |

`reader_mode.dart` 同页其它行使用 `_setPreference(preference, value)`：捕获 `ReaderPresetStore(...).capture()`，保存键为 `preference.key`，`isCurrent` 同时校验作用域捕获与「当前方案 id 未变」。`_skipFirstPage` 复制了这段逻辑但偏离了两处（保存键、`widget.onChanged` 时机），并且没有经过 `_preference` 的读取器（自行 `store.read`）。

## Decisions

### 1. 先复现定位，再改契约

实施第一步必须建立可复现路径，按以下顺序排除：

1. **写入被回弹**：分别在没有阅读方案、有阅读方案（`ReaderPresetStore` 选中）、漫画作用域三种情形下选择「是」，读 `appdata.settings` 与 `ReaderPreferenceStore.read(...)` 的实际值。
2. **保存键冲突/去重**：比对 `(cid, source, 'skipFirstPage')` 与 `preference.key`（`showSingleImageOnFirstPage`）两条保存链路；确认保存队列是否按 key 去重、`isCurrent` 是否会因 key 不同而误判为过期。
3. **菜单交互**：`components/select.dart` 用 `showMenu` + `RelativeRect.fromLTRB(offset.dx, offset.dy + size.height + 2, offset.dx + size.width, offset.dy)`，注意 `bottom < top` 是反的；在阅读器内置面板（窄、滚动容器内）确认菜单是否出现在视口内、点击「是」是否真的回调 `onTap(1)`。
4. **层遮蔽**：`ReaderPreferenceStore.readRaw` 在 comic/device/global 之间的解析顺序，是否出现「写到 A 层、读的是 B 层」。

把 1–4 的实测结果写入交付说明；只有定位到根因才允许修改。禁止用「强制 setState」或「写入后再读一次」掩盖。

### 2. 统一写入路径

`_skipFirstPage` 改为复用 `_setPreference(ReaderPreferences.showSingleImageOnFirstPage, value)`（保存键、作用域捕获、`isCurrent`、`onChanged` 与同页其它行完全一致）。这样自然获得：

- 当前方案编辑时写入方案层（`writePresetField`），否则写作用域层；
- 保存失败/过期有统一反馈（`SettingsSaveState`）；
- 读取与写入使用同一 `ReaderPreferenceScope`（都来自 `_thumbnailScope`）。

若复现发现 `Select` 菜单定位问题，则在 `Select` 或该行自身修正定位（不扩大到全站重构），并补一条点击命中测试。

### 3. 单一可见入口

两处控件写同一 key 是长期风险。决策：

- 保留 `reader_mode.dart` 的「跳过首页」作为**唯一**入口（它在阅读模式页、与每屏页数同组，符合 owner 的使用路径）；
- `settings/reader.dart` 的 gallery 段旧开关改为不再渲染（或在同一段内改为指向同一入口的说明），并删除其写入路径，避免两处各自翻转；
- 迁移：该行为不改偏好 key 与默认值，老数据无需迁移；仅减少一个重复 UI。
- 若实施时发现旧开关承担了 gallery 模式特有的可发现性（例如阅读模式页在该模式下不出现），则在 `reader_mode.dart` 里放宽出现条件而不是保留两条写路径；不得同时保留两个可写控件。

### 4. 语义保持并写清

「是」对应 `showSingleImageOnFirstPage = true`（首页单独成屏），与 `ReaderPageLayout` 现有行为一致。本次不改分页算法；在 delivery 中明确写清该值对首屏的实际效果，供 owner 验收时确认是否符合「跳过首页」的预期。若 owner 认为是标签与行为不符，另立 change 处理文案或新行为，不在本次夹带。

### 5. 测试策略

- 真实控件测试：`ReaderModeSettings` 直接 pump，点 `Select` → 点菜单项「是」→ 断言 `Select.current` 为「是」、`appdata.settings` 里对应层的值已变。
- 持久层测试：`ReaderPreferenceStore` 在 global/device/comic 三层各写一次并读回；有方案时写到方案。
- 重启等价：用现有「重新创建 store/重新读取 settings」模式断言保持；不依赖真实进程重启。
- 首屏行为：`ReaderPageLayout` 单元测试已在别处覆盖，本次补一条「值变化后 `pageCount`/`firstImageOnPage` 相应变化」的联动断言，证明选择有可观察效果。

## Risks / Trade-offs

- [根因可能不止一个] → 按 §1 的顺序逐条排除，交付说明需列出每条结论（成立/不成立），不允许只写「已修复」。
- [删除旧开关会让 gallery 用户少一个入口] → 改为在阅读模式页放宽出现条件，保留可达性；两处不再同时可写。
- [方案层与作用域层的既有绑定语义敏感（B3 回归区）] → 复用 `_setPreference` 而不是新写一套；测试覆盖「选方案后修改仍写同一方案」。
- [owner 预期的「跳过首页」可能不是首页单张] → 明确记录在 delivery 与 design，验收时由 owner 确认；不静默改语义。

## Migration Plan

无数据格式迁移。偏好 key、默认值与预设字段列表不变；只改控件数量与写入路径。回滚方式：恢复 `_skipFirstPage` 原写入代码并还原旧开关渲染即可。
