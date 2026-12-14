# 交付说明

## 1. 现象与根因

- 现象：macOS 窗口化时拖标签 → 窗口与标签一起动；全屏时正常。
- 根因：`TitleBarStyle.hidden` 通过 `.fullSizeContentView` 让 AppKit 的标题栏条带覆盖到标签行；条带内的 mouse-down 由 **NSThemeFrame** 发起窗口拖动，并与派发给 Flutter 的事件并行。`isMovableByWindowBackground` 与 `mouseDownCanMoveWindow` 都管不到这条路径。

## 2. 定位过程（逐步排除）

| 证据 | 结论 |
|---|---|
| 探针打印 `Offset(542.9, 27.7)` | 按下事件到达 Flutter |
| 空白区拖动整体 `IgnorePointer` 后窗口仍移动 | 与 Dart 代码无关 |
| 全屏时拖动标签正常 | 只在标题栏条带内发生 |
| `isMovableByWindowBackground = false`、运行时改 `mouseDownCanMoveWindow` 均无效 | 不是视图层 |
| `isMovable = false` 后窗口不再跟动 | 是 NSThemeFrame |

## 3. 改动文件

- `macos/Runner/MainFlutterWindow.swift`：`isMovableByWindowBackground = false` + `isMovable = false`；删除中途尝试的运行时子类改写。
- Dart 侧无改动（`WorkspaceWindowDragArea`、`DragToMoveArea` 保持原样，调用 `startDragging()`）。

## 4. 取舍

- `isMovable = false` 关掉了「点标题栏拖动窗口」，但 `startDragging()` 走 `performDrag(with:)`，不依赖 `isMovable`——因此空白区拖动与交通灯旁拖动照常可用（owner 已确认）。
- 未采用「去掉 `.titled`、自绘红绿灯」的 borderless 方案：该方案会改变窗口观感，本修法无需付这个代价。

## 5. 命令与计数

- `fvm flutter analyze --fatal-infos --fatal-warnings` → 0 项
- 标签相关测试：`workspace_tab_strip_test` + `workspace_tab_reorder_lifecycle_test` → 9 通过
- 实机：macOS 拖动标签只重排、窗口不动；空白处拖动窗口正常（owner 2026-12-15 确认）

## 6. 局限

- 该修复依赖 `window_manager.startDragging()` 在 `isMovable = false` 时可用（已实测）。若未来更换窗口管理库或升级插件，需要复查这一点。
- 仅在 macOS 验证；Linux/Windows 没有标题栏条带这一层，不受影响。
