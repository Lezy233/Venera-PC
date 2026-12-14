# Design

## 1. 现象与归因

- 现象：macOS 上按住标签拖动 → 窗口整体移动，标签顺序不变；Linux 上长按后拖动可重排。
- 代码现状：`_ReorderableTab` 只挂了 `onLongPressStart/MoveUpdate/End`（长按 500ms 后才开始重排）；窗口移动由 `WorkspaceWindowDragArea`（空白区背景层）与 `window_frame` 的 `DragToMoveArea`（交通灯旁）显式触发。
- 归因：macOS 在隐藏标题栏（`TitleBarStyle.hidden` → `.fullSizeContentView`）下，标题栏高度的区域会被系统当作可拖动表面；指针按下后立刻移动时，长按识别器尚未满足 500ms，拖动先被窗口吃掉。因此「长按能拖」在 Linux 成立、在 macOS 不成立。

## 2. 方案

两层同时收紧：

1. **原生层**：`MainFlutterWindow.awakeFromNib` 里设 `isMovableByWindowBackground = false`，让标题栏区域不再由系统接管拖动；窗口移动只保留显式的 `startDragging()` 调用（空白区、交通灯旁）。
2. **Dart 层**：`_ReorderableTab` 增加 `onHorizontalDragStart/Update/End`，越过滑动阈值即开始重排；长按路径保留给触屏。这样即使某一平台仍存在原生拖动，标签也能先拿到手势。

## 3. 取舍

- 立即拖动会让「点击标签」的判定依赖滑动阈值：阈值内仍按点击处理，超过则进入重排，与常见浏览器标签栏一致。
- `isMovableByWindowBackground = false` 后，窗口只能从显式拖动区移动；标题栏其余空白（标签行背景）仍由 `WorkspaceWindowDragArea` 承接，行为不变。

## 4. 验证

- 自动化：`workspace_tab_strip_test`、`workspace_tab_reorder_lifecycle_test`、`workspace_tabs_test` 全绿；新增拖动路径不改变既有断言。
- 实机：macOS 上按住标签拖动 → 只换位、窗口不动；空白处拖动 → 窗口移动（owner 验收）。

## 5. 最终结论（2026-12-15）

定位过程（owner 在 macOS 上逐轮反馈）：

1. 标签按下事件**到达** Flutter（探针打印 `Offset(542.9, 27.7)`）；
2. 把空白区窗口拖动整体 `IgnorePointer` 后，窗口**仍**被拖走 → 与 Dart 代码无关；
3. **全屏时拖动标签正常** → 问题只出现在窗口化时的标题栏条带；
4. `isMovableByWindowBackground = false` 与运行时改写 `mouseDownCanMoveWindow` 都无效；
5. `isMovable = false` 后窗口不再跟动，标签正常重排 → 起拖动的是 **NSThemeFrame** 本身。

结论：隐藏标题栏（`.fullSizeContentView`）让 AppKit 的标题栏条带覆盖到标签行，条带内的 mouse-down 由 NSThemeFrame 直接发起窗口拖动，且与派发给 Flutter 的事件并行发生。

最终修法：`isMovable = false`。窗口移动不受影响，因为 Dart 拖动区调用 `windowManager.startDragging()` → `performDrag(with:)`，它不依赖 `isMovable`。运行时改类与 `isMovableByWindowBackground` 一并删除。
