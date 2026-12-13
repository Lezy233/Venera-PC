# Design

## Context

`ComicList` 在分页模式（`comicListDisplayMode == 'paging'`）下渲染页码选择器，点击中间页码区打开 `ContentDialog` 跳页对话框（`appNavigation.rootContext` 上的 `showDialog`）。

现状（HEAD `c8643f9`）：

- 对话框内 `TextField` 没有 `autofocus`；输入值靠 `onChanged` 写入局部变量 `value`。
- 只有「跳转」按钮会提交；提交时先 `Navigator.pop()` 再校验，非法输入会在对话框已关闭后再弹提示。
- `keyboardType`、`FilteringTextInputFormatter.digitsOnly`、`_maxPage` 上限已存在。

工作树里另有一份未提交实现（`_showJumpToPageDialog` 抽出 + `autofocus` + `onSubmitted`，并新增 widget 测试）。它不是本 change 的产物，实施前必须按任务 1.1 显式裁定，不能默认它正确、也不得回滚删除。

## Decisions

### 1. 单一提交路径

抽出局部 `submit()`：解析 → 校验 → 合法则 `pop()` 并跳转，非法则提示并保留对话框。`onSubmitted` 与「跳转」按钮都调用它。这样 Enter 与点击不可能出现语义分叉，测试也只需断言同一结果。

### 2. 非法输入保留对话框并保留焦点

校验失败时不关闭对话框：`context.showMessage(message: "Invalid page".tl)` 之后把焦点重新交回输入框（或依赖 `TextField` 仍持有焦点）。理由：跳页是连续试错动作，关掉再重开代价高；同时避免 HEAD 那种「先关后报错」的反馈错位。

### 3. 焦点归属

用 `TextField.autofocus: true`，不额外自建 `FocusNode`。对话框由 `showDialog` 打开，打开当帧即可打字；实现时须确认在真实入口（搜索/收藏分页列表）上焦点确实落在输入框，而不是被对话框的默认焦点遍历抢走。

### 4. 工作树既有改动的处理

- 若裁定采纳：在 tasks 1.2 明确「采纳工作树实现」，实施者只做必要修正（例如非法输入不关对话框），并在交付说明记录来源。
- 若裁定重写：实施者按本 design 重新实现，删除或保留工作树差异都须在交付说明写清，不得静默丢弃他人改动。

裁定由 architect 在派活时给出，executor 不得自行决定。

### 5. 测试策略

在 `test/features/comic_widgets/comic_list_test.dart` 追加真实控件用例（沿用文件内既有 `appdata.settings` 设置/还原写法）：

1. 分页模式渲染后点击页码区 → `TextField` 获得焦点（`tester.binding.focusManager.primaryFocus` 或 `tester.widget<EditableText>` 的焦点）。
2. 输入合法页码 + 发送 Enter → 目标页加载、对话框关闭。
3. 输入 0 / 超过 `_maxPage` / 空 → 提示出现、对话框仍在、未跳转。
4. 走「跳转」按钮 → 与 Enter 相同结果（等价性）。

不使用「只断言 widget 声明了 autofocus」这种静态断言。

## Risks / Trade-offs

- [非法输入保留对话框与 HEAD 行为不同] → 属有意改进，写入 spec 场景；不涉及持久化或跨页契约。
- [自动聚焦在窄窗/文本缩放 150% 下可能被弹出动画吞掉] → 任务 5 用真实入口（分页搜索结果）复核，不以单元测试替代。
- [工作树改动归属不清] → 任务 1.1 强制核对并记录，禁止实施者以「已有改动」为由跳过验收。

## Migration Plan

无数据迁移；纯交互修正。发布后旧行为立即被替换，无需设置项或兼容开关。
