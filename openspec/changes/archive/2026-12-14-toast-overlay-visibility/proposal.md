# Proposal

## Why

2026-12-13 的 `jump-to-page-keyboard` GUI 走查（Linux / niri-stage）发现：非法页码提交后，对话框按预期保持打开、页码不变，但界面上**没有任何提示**。同一份交付里的 widget 测试却是绿的。

原因是测试只验证了一半链路。`comic_list_test.dart` 注入 `registerShowMessageHandler` 收集消息字符串，断言的是「消息被发出」；而真正把消息画到屏幕上的 `showToast` → `OverlayWidgetState` → `OverlayEntry` 这一段完全没有被覆盖。

在应用里加临时探针实测（取证后已还原，仓库无残留）：

- `ctx=Builder state=true` —— 从对话框 context 找得到 `OverlayWidgetState`
- `overlay=true` —— `overlayKey.currentState` 非空
- `_ToastStack` 正常构建，`toasts=1`，`MediaQuery.size=762x952`，`bottom=24`
- `_ToastOverlay` 实际布局在 global `(333, 889)`、`size 96x35`、底色 `#F1F0F5`（`inverseSurface`）、前景 `#2F3034`

也就是说 toast 被正确布局在视口内、颜色与背景对比强烈，**却没有被绘制**：300 帧 `grim` 连拍（覆盖触发前后 15 秒以上）与该帧比较，最大差异 391 像素且集中在光标闪烁区；toast 所在的屏幕区域零像素变化；日志无异常。

推断：toast 的 Overlay 位于路由内容之下，被页面整块覆盖。这解释了为什么任何从路由内触发的消息都不可见，也解释了为什么测试一直是绿的。

## What Changes

- 提示消息（toast）SHALL 绘制在路由内容之上，无论消息来自普通页面还是对话框。
- toast 的定位 SHALL 相对可见视口计算，不得因宿主层级变化而偏移或裁切。
- toast 不得拦截指针与键盘：不得遮挡可点击区域、不得抢焦点、不得阻断 Escape。
- 新增结构级回归测试：断言 toast 的 element 树里**没有** `Navigator` 祖先（即不在路由子树内），且其 RenderBox 落在视口矩形内。仅断言「handler 收到消息」不再算通过。
- 保持既有行为：默认 2 秒自动消失、多条纵向堆叠、样式与 `inverseSurface` 配色不变。

## Capabilities

### New Capabilities

- `components/toast-visibility`: 规定提示消息的可见性契约——绘制层级、定位、非拦截性，以及「测试必须验证绘制而非仅验证发出」的验收要求。

### Modified Capabilities

无。`components/comic-list-paging` 中「非法输入给出提示」的语义不变，本 change 只保证该提示真的可见。

## Impact

- 影响 `lib/components/message.dart`（`showToast` / `OverlayWidgetState`）与 `lib/main.dart` 中 `OverlayWidget` 的挂载位置。
- 可能影响所有调用 `context.showMessage` 的位置（数量多，但调用方签名不变）。
- 新增测试文件；不改 `pubspec.yaml` / `pubspec.lock`；不新增翻译词条。
- 若最终采用「把 entry 插入根 Overlay」的方案，需确认 dialog 关闭、路由替换时不产生悬挂 entry。

## Out of Scope

- 不改 toast 的视觉设计、动画曲线与配色。
- 不改 SnackBar / `showDialogMessage` / `showConfirmDialog` 等其它消息形态。
- 不处理「消息队列去重」「同一消息合并」等产品策略。
- 不追溯修复历史归档 change 的测试写法；只在本 change 内补一条结构性回归测试作为范式。
