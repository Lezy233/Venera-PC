# Tasks

> 环境：`export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897`，Flutter 用 fvm 3.47.7。
> 分支：只在 `dev` 上做，不 merge / 不 rebase / 不 push。

## 1. 现状与可行性

- [x] 1.1 记录现有标签行的三层手势结构（滚动 / 长按重排 / 漫画 DragTarget）与各自行号，作为重写前的基线。
- [x] 1.2 确认 `ReorderableListView` 在当前 Flutter 3.47.7 下的横向用法与 `onReorder` 索引语义（插入槽位 vs 最终位置），写出换算公式。
- [x] 1.3 确认 `ReorderableDragStartListener` 只响应主键拖动、不吞右键与双击（避免与右键菜单、双击新建冲突）。

## 2. 实现

- [x] 2.1 用 `ReorderableListView.builder` 替换 `SingleChildScrollView + Row`，`buildDefaultDragHandles: false`。
- [x] 2.2 每个标签用 `ReorderableDragStartListener(index: i)` 包裹，保留 `_ComicDropTarget` 在外层。
- [x] 2.3 `onReorder` 做「插入槽位 → 最终位置」换算后调用既有 `reorder`，不改 `WorkspaceRecord` 语义。
- [x] 2.4 删除手写的 `onLongPressStart/MoveUpdate/End` 与 72px 阈值逻辑；`workspaceTabDragActive` 改由拖动把手开始/结束驱动。
- [x] 2.5 保留右键菜单、双击空白新建、空白拖动窗口、新建按钮可达性。

## 3. 测试

- [x] 3.1 拖动重排：左移、右移、跨多格各一条，断言顺序与激活标签。
- [x] 3.2 现场与持久化：重排后现场不丢、零增量请求、重建快照后顺序保持。
- [x] 3.3 互不干扰：右键菜单、双击空白、漫画拖入、空白拖动窗口各一条回归。
- [x] 3.4 既有用例复核：`workspace_tab_strip_test`、`workspace_tab_reorder_lifecycle_test`、`workspace_tabs_test`、`workspace_tab_input_test`、`bookshelf_workspace_test` 全绿，零新增 skip。

## 4. 自检与交付

- [x] 4.1 `fvm flutter analyze --fatal-infos --fatal-warnings` 0 项。
- [x] 4.2 `git diff --check` 干净；`pubspec.lock` 零差异；`workspace_record.dart` 零差异。
- [x] 4.3 编写 `delivery.md`：旧结构、新结构、索引换算、删掉的手写逻辑、命令与计数、局限（动画手感待调）。

## 5. 实机验收（待 owner）

- [x] 5.1 macOS：按住标签拖动 → 标签跟手换位、窗口不动、松手落位正确。
- [x] 5.2 Linux：同上，且不再需要长按。
- [x] 5.3 两种平台各确认一次：右键菜单、双击空白新建、空白拖动窗口、漫画拖入标签栏均正常。
