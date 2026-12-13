# Proposal

## Why

owner 反馈「搜索 → 跳转到页面」对话框打开后需要先用鼠标点一次输入框才能输入数字，按下 `<enter>` 也不提交，必须再用鼠标点「跳转」。这是纯键盘流程的中断：翻页是高频动作，对话框却没把焦点交给输入框，也没有把 Enter 绑定到提交。

现状需先核查：`lib/features/comic_widgets/comic_list.dart` 的跳页对话框在 **HEAD 上**使用 `onChanged` 收集值、没有 `autofocus`、没有 `onSubmitted`；工作树里存在一份**未提交**的改动（非本 change 产出）已声明 `autofocus` 与 `onSubmitted`，并附带一条测试。本 change 必须先裁定该工作树改动的去留，再用真实控件锁定行为，不得以「代码里有 autofocus」代替验收。

## What Changes

- 跳页对话框的输入框 SHALL 在对话框打开后立即获得键盘焦点，用户可直接输入数字。
- 按下 Enter SHALL 与点击「跳转」等价：同一条校验与跳转路径，不允许出现两条语义不同的分支。
- 非法输入（空、非数字、0、超过最大页）SHALL 给出提示并保持对话框打开、焦点留在输入框；合法输入 SHALL 关闭对话框并跳转。
- 数字过滤、数字键盘、最大页限制等既有约束保持不变。
- 新增真实控件回归测试：打开对话框 → 断言焦点在输入框 → 输入 → 按 Enter → 断言页码改变；覆盖非法输入与按钮点击等价路径。

## Capabilities

### New Capabilities

- `components/comic-list-paging`: 规定漫画列表翻页控件中「跳转到页面」对话框的键盘焦点与提交契约。

### Modified Capabilities

无。翻页按钮、页码输入上限和列表加载路径保持现有语义。

## Impact

- 影响 `lib/features/comic_widgets/comic_list.dart`（`_showJumpToPageDialog`）与 `test/features/comic_widgets/comic_list_test.dart`。
- 复用既有 `.tl` 词条：`Jump to page`、`Page`、`Jump`、`Invalid page`（`assets/translation.json` 的 zh_CN 与 zh_TW 均已存在），预计不新增词条；若实现中引入新文案，必须同时补 zh_CN/zh_TW。
- 不改 `pubspec.yaml`/`pubspec.lock`，不改搜索/收藏数据契约。

## Out of Scope

- 不改翻页按钮布局、页码选择器尺寸与设计语言例外（按 `design-spec.md` §4/§7.3 保持现状）。
- 不新增「跳转到百分比」「跳转到章节」等其它跳转形态。
- 不处理阅读器内的页码跳转（`reader/` 有自己的进度组件）。
