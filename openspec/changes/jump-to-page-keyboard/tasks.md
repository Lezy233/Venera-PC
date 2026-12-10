# Tasks

> 顺序不可跳步：先核查现状与工作树改动归属，再实施，最后用真实控件锁定回归。
> 环境：`export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897`，Flutter 用 fvm 3.47.7（`.fvmrc`）。

## 1. 现状核查与归属裁定

- [x] 1.1 核对 HEAD 与工作树的差异：`git show HEAD:lib/features/comic_widgets/comic_list.dart` 中跳页对话框无 `autofocus`/`onSubmitted`；`git diff lib/features/comic_widgets/comic_list.dart test/features/comic_widgets/comic_list_test.dart` 显示工作树已有未提交实现与测试。把两条结论（HEAD 行为、工作树来源非本 change 产出）写进交付说明。验收点：结论可复现，实施前未对工作树做任何回滚或清理。备注：已复核 HEAD `cc07dfc` 无自动聚焦/Enter 提交且按钮先关闭再校验；工作树已有实现与测试，来源非本 change，未回滚或清理。
- [x] 1.2 由 architect 裁定工作树实现「采纳 / 重写」，executor 按裁定执行并把裁定原文记入交付说明。验收点：交付说明含裁定结论；未出现第三种处理方式（既不采纳也不删除地搁置）。备注：采纳；owner 已明确拍板采纳工作树未提交实现作为基线，不清理、不重写、不 reset，裁定原文已写入交付说明。
- [x] 1.3 在真实入口复现当前问题并记录：分页模式列表 → 点击页码区 → 观察焦点位置与 Enter 行为（HEAD 或裁定后的基线）。验收点：记录「打开后需点击才可输入」「Enter 不提交」是否成立；若工作树实现已修复，则记录修复后的实测行为。备注：HEAD 两项问题均成立；以真实 `ComicList` 控件跑采纳基线时打开后焦点已在输入框，但 Enter 用例因控制器在退出动画期间过早 dispose 而失败，留待 2.x 必要修正。

## 2. 实现

- [x] 2.1 实现/采纳单一 `submit()` 路径：解析、校验（空/非数字/≤0/超过 `_maxPage`）、合法则关闭并跳转、非法则 `showMessage("Invalid page".tl)` 且保留对话框。验收点：Enter 与按钮调用同一函数，代码中不残留两套提交逻辑。备注：采纳现有 `submit()`，Enter 与按钮均直接调用；以局部文本值替代提前释放的控制器，保留完整校验、提示及合法后关闭跳转。
- [x] 2.2 让输入框在对话框打开时获得焦点（`autofocus: true`，不新增自定义 `FocusNode`）；保持 `keyboardType`、`digitsOnly`、`TextInputAction.go`。验收点：真实入口打开后无需点击即可输入。备注：保留全部既定属性且未新增 `FocusNode`；真实 `ComicList` 控件用例验证打开后主焦点在输入框，直接输入并通过 Enter 跳转。
- [x] 2.3 校验失败后的焦点处理：提示出现后焦点仍在输入框，用户可直接改为合法值再次提交。验收点：连续两次提交（先非法后合法）无需鼠标介入。备注：真实控件回归发现 Enter 会使主焦点退到对话框 FocusScope，现复用 TextField 内部既有节点恢复焦点，未新增自定义 FocusNode；空/0/超最大页后焦点均在输入框，直接改为合法值并 Enter 跳转通过。
- [x] 2.4 复核文案：确认 `Jump to page`、`Page`、`Jump`、`Invalid page` 在 `assets/translation.json` 的 zh_CN 与 zh_TW 均存在；若实现引入任何新用户可见文案，必须走 `.tl` 并同时补 zh_CN/zh_TW。验收点：无新增硬编码中英文；若有新增 key，两语言同时补齐。备注：已用 JSON 解析逐项确认四个 key 在 zh_CN/zh_TW 均存在；实现复用 `.tl`，未新增用户可见文案，翻译文件零改动。

## 3. 回归测试

- [x] 3.1 新增真实控件用例：打开对话框后断言主焦点在输入框（不是静态断言 widget 属性）。验收点：把 `autofocus` 移除后该用例必须失败（可临时验证一次再还原）。备注：用例断言 `focusManager.primaryFocus` 与输入框节点相同；临时移除 `autofocus` 后以 FocusScope/输入框不匹配失败（exit 1），还原后单用例 1/1 通过。
- [x] 3.2 新增 Enter 提交用例：输入合法页码 → 发送 Enter → 断言目标页被请求/页码显示更新、对话框已关闭。验收点：断言落在真实加载或页码状态上，不只断言 `onSubmitted != null`。备注：真实 `loadPage` 记录由 `[1]` 变为 `[1, 3]`，页码显示 `Page 3 / 5` 且对话框关闭；非静态回调断言。
- [x] 3.3 新增非法输入用例：空值、`0`、超过最大页三种输入分别提交 → 提示出现、对话框仍在、焦点仍在输入框、页码未变。验收点：三种输入均有断言。备注：三种输入逐一断言消息处理器收到且界面显示 `Invalid page` Toast、对话框保留、主焦点在输入框、`Page 1 / 5` 与请求记录 `[1]` 不变；同用例继续以合法值纠正并跳转。
- [x] 3.4 新增等价性用例：相同输入的按钮提交与 Enter 提交结果一致。验收点：两条路径断言同一终态。备注：按钮与 Enter 均以输入 `3` 断言对话框关闭、`Page 3 / 5`、真实请求 `[1, 3]`，两条路径终态一致。
- [x] 3.5 复跑 `test/features/comic_widgets/` 下与漫画列表/分页相关的既有测试（至少 `comic_list_test.dart`），确认零失败零新增 skip。验收点：命令与计数写入交付说明。备注：`fvm flutter test --no-pub test/features/comic_widgets/` 全目录 159 通过、0 失败、0 skip（含 comic_list_test.dart 4 项）。

## 4. 自检与交付

- [x] 4.1 运行 `fvm flutter analyze --fatal-infos --fatal-warnings`（先在 `tool/code_audit` 执行 `dart pub get --enforce-lockfile`），保持基线 0 项。验收点：0 项，命令输出写入交付说明。备注：锁文件模式依赖准备成功；`fvm flutter --version` 确认 Flutter 3.47.7，执行 `fvm flutter analyze --fatal-infos --fatal-warnings` 输出 `No issues found! (ran in 24.1s)`、0 项，退出码 0。
- [x] 4.2 `git diff --check` 干净；确认 `pubspec.lock` 零差异。验收点：两项均为空/零差异。备注：`git diff --check` 与 `git diff --stat pubspec.lock` 均 exit 0、无输出；未改依赖锁文件。
- [x] 4.3 编写 `openspec/changes/jump-to-page-keyboard/delivery.md`：现状核查结论、裁定来源、改动文件、命令与计数、局限（真实 GUI 证据待 owner）。验收点：交付说明含以上五节。备注：已创建交付说明，完整记录 owner 裁定原文、HEAD/工作树结论、必要修正、逐条验收命令与计数及真实 GUI 局限。

## 5. 真实入口验收（待 owner）

- [ ] 5.1 在真实搜索结果分页列表上走查：打开对话框 → 直接输入 → Enter 跳转；再测非法输入与按钮提交。验收点：与 spec 场景逐条一致；窄窗与 150% 文本缩放下对话框不溢出。
- [ ] 5.2 记录 GUI 走查路径与结论到交付说明（截图按仓库规则不入库）。验收点：owner 可据此复验。

## Workflow follow-up

- owner 验收通过后归档，并把 `components/comic-list-paging` 合入正式 specs。
- 若 1.1 发现工作树改动应归属另一个 change，architect 需在派活前先处理归属，不得让本 change 吸收来历不明的实现。
