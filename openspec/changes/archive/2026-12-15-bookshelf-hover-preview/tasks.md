# Tasks

> 环境：`export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897`，Flutter 用 fvm 3.47.7（`.fvmrc`）。
> 前置：`workspace-navigation-history` 已合入（两者都会改 `bookshelf_workspace.dart` 的工具栏区域）。

## 1. 现状核查

- [x] 1.1 核对 `BookshelfWorkspace` 的三种形态与渲染条件（固定展开 / compact overlay / 收起不渲染），记录 `expanded` 来源（`appdata.implicitData['bookshelfExpanded']`）与 `_toggle` 的保存路径。验收点：结论含行号；确认收起时侧栏子树完全不构建。
- [x] 1.2 核对开关实现：合并顶栏 `DesktopBookshelfToggle`（`desktop_top_bar.dart`）与 `BookshelfWorkspace` 自带工具栏按钮（`showToolbar: true`）两条路径都调用同一 `toggle`；确认当前无 hover 状态上报、无焦点处理。验收点：两条路径都要接上（测试宿主也需生效）。
- [x] 1.3 核对侧栏内容与搜索入口：`buildBookshelfNavigation()` 顶部「Search」`TextButton.icon` → `chrome.openGlobalSearch()`；确认预览复用同一 widget 时的 Element/State 影响与焦点遍历顺序。验收点：写出复用结论与需要的 `FocusTraversalGroup` 位置。

## 2. 实现

- [x] 2.1 新增 `lib/components/bookshelf_preview.dart`：`bookshelfPreviewPointer` / `bookshelfPreviewFocus` 两个 `ValueNotifier<bool>`（含 dispose 约定：全局单例，不在 widget dispose 中销毁）。验收点：不接入 `DesktopChromeController`，不改 chrome 结构。
- [x] 2.2 开关上报：为两处开关加 `MouseRegion(onEnter/onExit)` 与 `Focus(onFocusChange)`，写入 2.1 的 notifier；不改变点击行为。验收点：悬停/聚焦只改 notifier，不触发 `saveSetting`。
- [x] 2.3 预览层渲染：在 `BookshelfWorkspace` 的 `Stack` 增加 `Positioned` 预览层（宽度沿用 `AppSizes.bookshelfWidth` 约束），`Material` + 右侧 1px `shellBorder` + `AppShadows.floating`，内容复用 `widget.navigation`；显示条件为「非 compact + 非 expanded + 非 immersive + 指针/焦点在开关」。验收点：内容区 `left` 不变；无 `ModalBarrier`。
- [x] 2.4 延迟与宽限期：进入延迟 `AppMotion.fast`，离开面板延迟同值关闭；面板 `MouseRegion.onEnter` 取消离开计时器，`onExit` 重新启动；所有计时器在 `dispose` 中取消。验收点：无「关闭后仍回调 setState」的异常，测试可用 `tester.pump(duration)` 驱动。
- [x] 2.5 Escape 与焦点返回：预览显示时 Escape 关闭并把焦点送回开关（记录开关 `FocusNode` 或当前 `primaryFocus`）；不抢占其它全局 Escape 语义。验收点：键盘用例通过；预览出现时不调用 `requestFocus`。
- [x] 2.6 搜索与导航点击：预览内「搜索」调用既有 `chrome.openGlobalSearch()` 并关闭预览；导航项走既有导航语义并关闭预览。验收点：不新增搜索实现，不复制导航列表。
- [x] 2.7 形态互斥：compact、expanded、immersive 三个分支提前返回，不走预览逻辑；点击开关仍走 `_toggle()`。验收点：三个分支各有测试。
- [x] 2.8 文案与 token：不新增用户可见文案（复用 `Toggle bookshelf`/`Search` 等）；不新增尺寸/颜色字面量，必要时先登记到 `lib/design_system/tokens.dart` 再引用。验收点：`grep` 无新增 off-scale 字面量；若新增 key 两语言补齐。

## 3. 测试

- [x] 3.1 悬停显示与关闭：真实控件下把指针移入开关 → `pump` 超过延迟 → 预览出现；移出面板 → `pump` → 预览消失。验收点：断言预览存在/不存在与内容区偏移未变。
- [x] 3.2 无偏好写入：悬停显示/关闭前后读取 `implicitData['bookshelfExpanded']` 与保存调用计数，断言零写入。验收点：保存计数为 0。
- [x] 3.3 宽限期：指针离开开关并在延迟内进入面板 → 预览不消失；超过延迟未进入 → 关闭。验收点：两条时间边界用例。
- [x] 3.4 快速搜索：预览内点击「搜索」→ 断言打开全局搜索（既有入口被调用）且预览关闭。验收点：调用计数与预览状态同时断言。
- [x] 3.5 键盘等价：Tab 到开关 → 预览出现且焦点仍在开关；Tab 进入面板；Escape → 关闭且焦点回到开关。验收点：三条断言。
- [x] 3.6 互斥：compact 下悬停不出现预览（覆盖层行为不变）；expanded 下悬停无浮层；沉浸阅读下无预览。验收点：三条用例。
- [x] 3.7 回归：`bookshelf_workspace_test.dart`、`bookshelf_matrix_test.dart`、`desktop_top_bar_test.dart`、`sidebar_presentation_test.dart`、`bookshelf_density*_test.dart` 全绿，零新增 skip。验收点：命令与计数写入交付说明。

## 4. 自检与交付

- [x] 4.1 `fvm flutter analyze --fatal-infos --fatal-warnings` 保持 0 项（先在 `tool/code_audit` 执行 `dart pub get --enforce-lockfile`）。验收点：0 项。
- [x] 4.2 `git diff --check` 干净；`pubspec.lock` 零差异；`bookshelfExpanded` 偏好键与写入时机零变化。验收点：三项确认。
- [x] 4.3 编写 `delivery.md`：三种形态现状、改动文件、计时器与关闭证据、命令与计数、局限（真实指针手感由 owner 实机验收）。验收点：含以上五节。

## 5. 真实入口验收（待 owner）

- [x] 5.1 macOS 实机：收起侧栏 → 指针移到开关 → 预览出现 → 点「搜索」直接进搜索；斜向移动不闪烁；移出自动收。验收点：与 spec 场景逐条一致。
- [x] 5.2 键盘：Tab 到开关出现预览 → 能 Tab 进面板 → Escape 关闭并回到开关。验收点：实际操作记录。
- [x] 5.3 互斥复查：已展开侧栏、compact 窗口、沉浸阅读三种情况均无多余浮层；点击开关仍固定展开且重启后状态保持。验收点：三项均验证。
