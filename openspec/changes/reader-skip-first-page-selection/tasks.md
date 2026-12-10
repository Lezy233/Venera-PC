# Tasks

> 顺序要求：先复现与定位（1.x），再改（2.x），最后用真实控件锁定（3.x）。禁止先改代码再补理由。
> 环境：`export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897`，Flutter 用 fvm 3.47.7（`.fvmrc`）。

## 1. 现状核查与根因定位

- [x] 1.1 记录现状：`settings/reader_mode.dart` 的 `_skipFirstPage` 使用保存键 `(cid, source, 'skipFirstPage')`、`Select.current` 来自 `store.read(showSingleImageOnFirstPage)`；`settings/reader.dart:719` 的 `SwitchSetting` 写同一偏好。把两处行号、出现条件、写入通道写入交付说明。验收点：结论具体到行号与方法名。备注：已在 `delivery.md` §1.1 记录 `_skipFirstPage` / `saveSetting` / `ReaderPreferenceStore.read/write` 与旧 `SwitchSetting.reader` 的行号、可见条件和通道。
- [x] 1.2 复现「选不中」：分别在没有阅读方案、选中阅读方案、漫画作用域三种情形下选择「是」，记录（a）下拉回显、（b）`appdata.settings` 中该层的值、（c）`ReaderPreferenceStore.read` 的值。验收点：三种情形都有实测记录，明确哪些情形失败、哪些正常。备注：实施前真实控件测试 4/4 通过；三种要求情形及额外窄屏完整宿主均回显 Yes、对应层 raw=true、解析值=true，未复现失败，快照见 `delivery.md` §1.2。
- [x] 1.3 按 design §1 逐条排除根因：写入被回弹 / 保存键与去重 / `Select` 菜单定位（`RelativeRect.fromLTRB` 的 `bottom < top`）/ 层遮蔽。每条给出「成立/不成立 + 证据」。验收点：至少一条被证据确认为根因，或明确记录「未能复现」并附完整操作路径与设置快照。备注：`delivery.md` §1.3 已逐条给出不成立的实测/代码证据；四条真实菜单点击均成功，结论为「未能复现」，没有把键不一致冒认为已证实根因。
- [x] 1.4 若无法在本机复现，记录复现所需前置（方案名、作用域、每屏页数、阅读模式），并向 owner 索取一次操作录屏/步骤；不得在未复现的情况下凭猜测改代码。备注：`delivery.md` §1.4 已记录四条完整路径与设置快照，并列明向 owner 索取的录屏/步骤及方案、作用域、方向、模式等信息；按契约停在实现前，2.x 未改动。

## 2. 实现

- [ ] 2.1 把 `_skipFirstPage` 的写入改为复用 `_setPreference(ReaderPreferences.showSingleImageOnFirstPage, value)`：统一保存键、作用域捕获、`isCurrent`、`onChanged` 与失败反馈。验收点：该行不再出现自造保存键 `'skipFirstPage'`；`onTap` 的索引到 bool 映射（1 → true）保持。
- [ ] 2.2 若 1.3 定位到 `Select` 菜单定位问题：在该行或 `Select` 内修正 `RelativeRect`（保证菜单出现在锚点下方且在视口内），并补一条点击命中用例。验收点：修复前后各一次测试记录；不扩大到全站重构。
- [ ] 2.3 收敛双入口：移除或改造 `settings/reader.dart` 的旧开关，使该偏好只有 `reader_mode.dart` 一处可写；若旧开关承担 gallery 模式可发现性，则在 `reader_mode.dart` 放宽出现条件而不是保留两条写入路径。验收点：`grep -n "showSingleImageOnFirstPage" lib/features/settings/` 只剩一处写入。
- [ ] 2.4 文案复核：`Skip first page`（zh_CN「跳过首页」/zh_TW「跳過首頁」）与 `Yes`/`No` 均已存在，本次不新增 key；若合并旧开关需要新文案，必须同时补 zh_CN 与 zh_TW。验收点：新增 key 为 0，或两语言均补齐。
- [ ] 2.5 语义说明：在交付说明写清「是」= `showSingleImageOnFirstPage = true` = 首页单独成屏（与 `ReaderPageLayout` 现有行为一致），并注明若 owner 认为标签与行为不符需另立 change。验收点：说明与代码行为一致，可被 owner 直接复核。

## 3. 回归测试

- [ ] 3.1 真实控件用例：pump `ReaderModeSettings`（每屏 2 页）→ 点下拉 → 点「是」→ 断言控件回显「是」且对应层值已写入；再改回「否」同样断言。验收点：断言落在 `Select.current` 文案与持久值上，不只断言回调被调用。
- [ ] 3.2 场景矩阵：global / device / comic 三层各一条读写回环用例；选中阅读方案时一条「写入方案且重新应用后保持」用例。验收点：四类都有用例，且与 `settings/reader-scope-model` 既有语义一致。
- [ ] 3.3 持久等价：重建 settings/store 后读取仍为所选值（沿用仓库既有「重新读取 settings」模式）。验收点：一条用例覆盖重进页面与重启等价。
- [ ] 3.4 联动行为：值变化后 `ReaderPageLayout` 的页数与首页范围相应变化（单元断言），证明选择有可观察效果。验收点：两条方向（是/否）各一条断言。
- [ ] 3.5 保护回归：`test/features/settings/reader_presets_test.dart`、`reader_settings_persistence_test.dart` 以及 `test/features/reader/` 中涉及 `showSingleImageOnFirstPage` 的既有用例全绿，零新增 skip。验收点：命令与计数写入交付说明。

## 4. 自检与交付

- [ ] 4.1 `fvm flutter analyze --fatal-infos --fatal-warnings` 保持 0 项（先在 `tool/code_audit` 执行 `dart pub get --enforce-lockfile`）。验收点：0 项。
- [ ] 4.2 `git diff --check` 干净；`pubspec.lock` 零差异。验收点：两项均为空/零差异。
- [ ] 4.3 编写 `delivery.md`：复现记录与根因证据、改动文件、命令与计数、语义说明、局限（真实重启与实机走查待 owner）。验收点：含以上五节，且根因条目逐条有结论。

## 5. 真实入口验收（待 owner）

- [ ] 5.1 在阅读器内打开设置面板 → 每屏页数设 2 →「跳过首页」选「是」→ 关闭面板观察首屏变化；再重开面板确认显示「是」。验收点：三步连续完成，无回弹。
- [ ] 5.2 真实重启应用后复查该值保持；切换阅读方案后再复查不串值。验收点：重启与方案切换各验证一次并记录。
