# Proposal

## Why

标签栏的重排是手写的：`_ReorderableTab` 用「长按 500ms + 位移 72px 阈值」自己算换位，外面套着横向 `SingleChildScrollView`，再外面是窗口拖动区，标签上还挂着漫画拖入的 `DragTarget`。三层手势叠在一起，结果：

- macOS 上拖标签实际拖动整个窗口（原生标题栏拖动先赢）；
- 修了原生那层之后仍然无效（`isMovableByWindowBackground = false` 疑似被 `setTitleBarStyle` 覆盖）；
- Linux 上只能长按拖，手感极差，没有跟随反馈、没有间隙动画、没有边缘自动滚动。

Flutter 自带 `ReorderableListView`（横向标签栏是其标准用例），内部已经处理好手势竞技场、拖动浮层、间隙动画与边缘自动滚动。继续手写等于持续和框架对抗。

## What Changes

- 标签行 SHALL 改用 `ReorderableListView`（`scrollDirection: Axis.horizontal`，`buildDefaultDragHandles: false`）承载标签，每个标签用 `ReorderableDragStartListener` 作为拖动把手。
- 既有能力 MUST 保留：右键菜单（`Move left` / `Move right`，端点禁用）、漫画拖入标签栏、悬停态、拖动期间抑制窗口拖动、标签溢出时的「新建标签」按钮。
- 拖动 SHALL 在指针按下并移动后立即开始，MUST NOT 依赖长按。
- `WorkspaceRecord.reorder` 的「最终位置」语义保持不变；`onReorder` 需要把 `ReorderableListView` 的「插入槽位」语义换算成最终位置（`newIndex > oldIndex ? newIndex - 1 : newIndex`）。

## Capabilities

### New Capabilities

- `workspace/tab-reorder`: 规定标签重排的实现载体与语义换算，禁止再手写拖动判定。

### Modified Capabilities

无。

## Impact

- 主要影响 `lib/app_shell/workspace/workspace_tab_strip.dart`（重写标签行），可能小幅调整 `_ComicDropTarget` 的嵌套位置。
- 不改 `workspace_record.dart` 的语义与 JSON 结构。
- 现有测试 `workspace_tab_strip_test`、`workspace_tab_reorder_lifecycle_test`、`workspace_tabs_test` 需要按新结构复核；断言行为不变（顺序、激活、现场、持久化）。

## Out of Scope

- 拖动动画的具体时长与曲线（先用框架默认，手感后续再调）。
- 多行/换行标签栏（当前是单行横向滚动）。
- 窗口拖动的原生修复（另见 `macos-tab-drag-window-conflict`）。
