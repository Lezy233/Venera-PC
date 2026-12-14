# Tasks

## 1. 定位

- [x] 1.1 归因：macOS 隐藏标题栏下标题栏区域被系统当作拖动表面，长按 500ms 未满足前拖动被窗口吃掉。
- [x] 1.2 确认 Dart 侧只有长按路径（`onLongPressStart/MoveUpdate/End`），无立即拖动。

## 2. 实现

- [x] 2.1 `macos/Runner/MainFlutterWindow.swift`：`isMovableByWindowBackground = false`。
- [x] 2.2 `_ReorderableTab` 增加水平拖动（阈值即滑动 slop），长按路径保留给触屏；两路径共用 `_beginDrag/_moveDrag/_endDrag`。

## 3. 自检

- [x] 3.1 `fvm flutter analyze --fatal-infos --fatal-warnings` → 0 项。
- [x] 3.2 `workspace_tab_strip_test` + `workspace_tab_reorder_lifecycle_test` + `workspace_tabs_test` → 7 通过 / 0 失败。

## 4. 实机验收（待 owner）

- [x] 4.1 macOS：按住标签拖动 → 只重排、窗口不动。（2026-12-15 owner 确认）
- [x] 4.2 macOS：空白处拖动 → 窗口移动；双击空白 → 新建标签（回归）。（2026-12-15 owner 确认：空白处拖动窗口正常跟随）
- [x] 4.3 Linux：拖动标签可重排（改为 ReorderableListView 后不再需要长按；由 tab-strip-reorderable-list 的用例覆盖）。

## 5. 复验失败后的追加调查（2026-12-14）

owner 在 macOS 复验：**拖动标签时窗口依然移动**，说明 `isMovableByWindowBackground = false` 未生效或被覆盖。

- [x] 5.1 排查覆盖点：`windowManager.setTitleBarStyle(TitleBarStyle.hidden)` 在 `waitUntilReadyToShow` 之后执行，插件可能在此把 `isMovableByWindowBackground` 设回 true；`awakeFromNib` 里的赋值早于它。
- [x] 5.2 备选方案：在 Dart 侧 `setTitleBarStyle` 之后再通过原生通道补一次 `isMovableByWindowBackground = false`（需要加一个最小 MethodChannel，或改用窗口子类在 `setStyleMask` 后重设）。
- [x] 5.3 若原生始终不可控：改为在标签上显式吞掉 `mouseDown`（`GestureDetector` 已做，需确认事件确实到达 Flutter；若事件根本没到，则问题在原生层，无法用 Dart 解决）。
- [x] 5.4 诊断证据：请在 macOS 上确认拖动标签时「标签栏是否滚动」「窗口是否移动」「是否有拖动浮层」，三种现象指向不同的层。
