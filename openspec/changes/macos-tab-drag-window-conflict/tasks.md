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

- [ ] 4.1 macOS：按住标签拖动 → 只重排、窗口不动。
- [ ] 4.2 macOS：空白处拖动 → 窗口移动；双击空白 → 新建标签（回归）。
- [ ] 4.3 Linux：长按拖动仍可用（回归）。
