# jump-to-page-keyboard 交付说明

## 一、现状核查结论

- 通过 `git show HEAD:lib/features/comic_widgets/comic_list.dart` 复核：HEAD 的跳页对话框没有 `autofocus` 与 `onSubmitted`，仅用 `onChanged` 保存输入；「跳转」按钮先执行 `Navigator.pop()`，再解析和校验。因此代码路径确认 HEAD 的两项问题均成立：打开后需先点击输入框才能输入，Enter 没有提交路径；非法输入还会先关闭对话框再提示。
- 工作树在任务开始前已有 `lib/features/comic_widgets/comic_list.dart` 的未提交实现，以及 `test/features/comic_widgets/comic_list_test.dart` 的 78 行未提交用例；两者均非本 change 产出。本次未回滚、清理或重写该基线，只作必要修正并补齐验证。
- 采纳后的真实 `ComicList` 控件测试确认：对话框打开后 `focusManager.primaryFocus` 就是输入框节点；输入 `3` 并发送 `TextInputAction.go` 后，请求记录由 `[1]` 变为 `[1, 3]`，页码显示 `Page 3 / 5`，对话框关闭。空值、`0`、超过最大页均显示可见的 `Invalid page` Toast，保持对话框、输入框主焦点和 `Page 1 / 5` 不变，随后可不用鼠标直接改为合法页并提交。

## 二、裁定来源

owner 裁定原文：「采纳；owner 已明确拍板采纳工作树未提交实现作为基线，不清理、不重写、不 reset」。

## 三、改动文件

- `lib/features/comic_widgets/comic_list.dart`：采纳抽出的 `_showJumpToPageDialog`、`autofocus: true`、`TextInputAction.go` 与统一 `submit()`；Enter 和按钮共用解析、校验、提示、关闭及跳转路径。以局部文本值替代会在退出动画期间过早释放的控制器；非法输入不关闭对话框，并复用 TextField 内部既有焦点节点恢复焦点，未新增 `FocusNode`。保留数字键盘、`digitsOnly` 和 `_maxPage` 上限。
- `test/features/comic_widgets/comic_list_test.dart`：在既有 fixture 上以 `Res(..., subData: 5)` 建立最大页，补充真实主焦点、数字过滤、Enter 实际加载与页码更新、三种非法输入的可见 Toast/对话框/焦点/页码断言、非法后合法连续提交，以及按钮与 Enter 的请求记录、`onPageChanged`、关闭状态和页码终态等价性断言。
- `openspec/changes/jump-to-page-keyboard/tasks.md`：勾选并记录已完成的 1.3、2.1–2.4、3.1–3.5、4.1–4.3；5.1/5.2 保持未勾选。
- `openspec/changes/jump-to-page-keyboard/delivery.md`：记录本交付证据。
- `assets/translation.json` 未修改。JSON 解析确认 `Jump to page`、`Page`、`Jump`、`Invalid page` 在 zh_CN 与 zh_TW 均存在；实现复用 `.tl`，未新增用户可见文案。

## 四、命令与计数

- `fvm flutter --version`、`flutter --version`：两者均为 Flutter 3.47.7、Dart 3.13.5；本次实际使用 fvm 执行测试和 analyze。
- `fvm flutter test --no-pub --reporter expanded test/features/comic_widgets/comic_list_test.dart`：**4 通过、0 失败、0 跳过**。
- 焦点反向验证：临时移除 `autofocus` 后运行 `fvm flutter test --no-pub --reporter expanded test/features/comic_widgets/comic_list_test.dart --plain-name 'jump-to-page dialog focuses input and submits on Enter'`，按预期 **0 通过、1 失败**，失败显示主焦点为 `_ModalScopeState` 的 FocusScope 而非输入框；随后已恢复 `autofocus: true`，最终测试全部通过。
- `fvm flutter test --no-pub --reporter expanded test/features/comic_widgets/comic_list_test.dart test/features/comic_widgets/comic_list_lifecycle_test.dart`：漫画列表/分页相关测试 **8 通过、0 失败、0 跳过**。
- `fvm flutter test --no-pub test/features/comic_widgets/`：全目录复跑 **159 通过、0 失败、0 跳过**，输出 `All tests passed!`。
- 在 `tool/code_audit` 执行 `dart pub get --enforce-lockfile`（`PUB_HOSTED_URL=https://pub.dev`，代理按任务环境设置）：成功，输出 `Got dependencies!`；该锁文件零差异。
- `fvm flutter analyze --fatal-infos --fatal-warnings`：输出 `No issues found! (ran in 24.1s)`，**0 项**，退出码 0。
- `git diff --check`：无输出，退出码 0。
- `git diff --stat pubspec.lock`：无输出，**零差异**；未改依赖配置。

## 五、局限

- 以上证据来自代码路径核查和 Flutter 真实控件测试，不替代 macOS 真实窗口中的搜索入口走查。
- 真实搜索结果分页列表、操作系统键盘行为、窄窗与 150% 文本缩放下的布局仍待 owner 按 tasks 5.1/5.2 验收并记录；本交付未勾选这两项。
- 未执行 commit、push 或 archive，提交与归档仍待 owner 单独授权。

## 六、2026-12-13 GUI 走查（Linux，niri-stage 隔离桌面）

**环境**：`fvm flutter build linux --debug` 产物 `build/linux/x64/debug/bundle/venera-pc`；`niri-stage up gui --slot 1600x1000` 起嵌套 niri，`spawn` 拉起应用，`grim` 截图、`wlptr` 点击、`wtype` 键入。应用窗口 762×952（内容区约 530px），未触碰 owner 会话的焦点与剪贴板。

**数据面**：dev 数据目录 `~/.local/share/com.github.lezy233.veneranext/dev/comic_source` 原本为空（`搜索` 页报「没有可用的搜索源」）。为产生真实分页列表，在该目录放入离线桩源 `MockPaging.js`（`search.load` 返回 12 条/页、`maxPage = 5`，无网络请求），经 `设置 → 搜索源 → 添加` 导入。UI 走的是真实 `ComicList` 分页链路，不是测试 fixture。

**结果**

| 项 | 结论 | 证据 |
|---|---|---|
| 打开对话框即聚焦，无需点击输入框 | 通过 | `tmp/shots/g1-13-dialog.png` 打开后光标已在输入框内 |
| 直接键入 `3` + Enter 跳转 | 通过 | `g1-14-jump3.png`：`第 3 / 5 页`，条目 25–36，对话框关闭 |
| 按钮提交与 Enter 等价 | 通过 | `g1-19-button.png`：输入 `2` 点「跳转」→ `第 2 / 5 页`，条目 13–24，对话框关闭 |
| 非法输入不关闭对话框、页码不变、输入保留 | 通过 | `g1-15-invalid0.png`（`0`）、`g1-16-toast.png` / `g1-18-state.png`（`9`）对话框保持、仍为 `第 3 / 5 页` |
| 非法输入出现**可见** Toast | **未观察到** | 对 `0` 与 `9` 分别做 400 帧 / 200 帧连续 `grim`（间隔约 0.06–0.15s，覆盖 ≥60s），逐帧像素差最大 2578（按钮 hover 级），无 Toast 帧；对照：同一次连拍期间点击合法值会立刻改变页面 |
| 窄窗不溢出 | 通过 | 应用窗口本身仅 762×952，对话框完整显示无裁切 |
| 150% 文本缩放不溢出 | 通过（2026-12-13 复验） | 临时 `gsettings set org.gnome.desktop.interface text-scaling-factor 1.5` 后重启应用（`GDK_DPI_SCALE` 对 Flutter 无效，已验证），字号明显放大；侧栏收起、窗口 762×952 下打开对话框，标题「跳转到页面」、`页面` 标签、`跳转` 按钮均完整显示，无裁切无滚动。证据 `tmp/shots/scale-01.png`～`scale-05-dialog.png`；复验后已还原为 `1.0` |

**待裁定（不勾 5.1/5.2 的原因）**

1. 「可见 Toast」在 GUI 里不成立：`submit()` 的非法分支调用 `context.showMessage` → `showToast` → `context.findAncestorStateOfType<OverlayWidgetState>()`，若取不到则静默返回（`lib/components/message.dart:26`）。而 `comic_list_test.dart` 里的通过用例注入的是 `registerShowMessageHandler` 回调，只验证「消息被发出」，不覆盖「消息被渲染」。需要一条独立 change 判断是对话框 context 拿不到 `OverlayWidgetState`，还是 toast 层在桌面壳下不可见。
2. ~~150% 文本缩放需 owner 授权改全局 `text-scaling-factor` 后才可复验~~ —— 2026-12-13 已复验通过（见上表），系统设置已还原为 `1.0`。

**清理**：`niri-stage down gui` 已拆除虚拟桌面；桩源 `MockPaging.js` 留在 dev 数据目录供后续 GUI 复验（不在仓库内，不影响 `git status`）。
