# 交付说明

## 1. 旧结构的问题

```
Expanded
└─ Stack
   ├─ WorkspaceWindowDragArea(blank)        // 背景：拖窗口 + 双击新建
   └─ SingleChildScrollView(horizontal)     // 横向滚动
      └─ MouseRegion → Row
         └─ _ComicDropTarget × N
            └─ _ReorderableTab              // 长按 500ms + 位移 72px 手写重排
               └─ _Tab(InkWell)
```

同一块区域里三层手势竞争：横向滚动、长按重排、漫画 `DragTarget`。结果是拖动不稳定、macOS 上直接被原生标题栏拖动抢走、Linux 上只能长按且没有跟手反馈。

## 2. 新结构

```
Expanded
└─ Stack
   ├─ WorkspaceWindowDragArea(blank)
   └─ MouseRegion                            // hover 标记
      └─ Align + ReorderableListView.builder(
           scrollDirection: horizontal,
           shrinkWrap: true,
           buildDefaultDragHandles: false,
           footer: _ComicDropTarget(idx: length),
         )
           └─ item: Listener(key: ValueKey(tab.id))   // 驱动 workspaceTabDragActive
                └─ _ComicDropTarget
                   └─ ReorderableDragStartListener(index)
                      └─ _Tab(onSecondaryTap: 右键菜单)
```

## 3. 关键点

1. **索引换算**：`ReorderableListView.onReorder` 给的是插入槽位，`WorkspaceRecord.reorder` 要的是最终位置：
   ```dart
   final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
   reorder(oldIndex, target);
   ```
2. **删除的手写逻辑**：`_ReorderableTab` 整个类、`onLongPressStart/MoveUpdate/End`、72px 阈值、`_beginDrag/_moveDrag/_endDrag`、拖动透明度动画（框架自带浮层与间隙动画）。
3. **`workspaceTabDragActive` 改由 `Listener` 驱动**：`ReorderableDragStartListener` 没有开始/结束回调，用 `onPointerDown`（限主键）/ `onPointerUp` / `onPointerCancel` 维持，保证拖动期间背景层仍 `IgnorePointer`。
4. **`Align + shrinkWrap`**：让列表宽度贴合标签内容，否则横向列表会铺满整条并把空白区的双击新建与窗口拖动吞掉。
5. **右键盘**：菜单从旧的 `_ReorderableTab` 移到 `_Tab` 的 `onSecondaryTapUp`，端点禁用与「不进入拖动」保持不变。

## 4. 命令与计数

- `fvm flutter analyze --fatal-infos --fatal-warnings` → **No issues found（0 项）**
- `test/app_shell` + 两个跨 feature 拖拽用例 → **137 通过 / 0 失败**
- 其中：`workspace_tab_strip_test` 6（原 3 + 新增拖动右移/左移/跨多格）、`workspace_tab_reorder_lifecycle_test` 3、`workspace_tabs_test` 1、`workspace_tab_input_test` 2、`bookshelf_workspace_test` 1；跨 feature 漫画拖入 3
- `git diff --check` 干净；`pubspec.lock` 零差异；`workspace_record.dart` 零差异

## 5. 既有用例的唯一调整

`workspace_tab_input_test.dart` 增加 4 行：查尾部标签前先 `position.jumpTo(position.maxScrollExtent)`。

原因：`ReorderableListView.builder` 懒构建视口外 item，旧的 `Row` 一次性构建全部标签，原有 `ensureVisible` 在标签尚未构建时找不到 Finder。**断言本身未改**。

## 6. 局限

- 拖动动画的时长与曲线用的是框架默认，手感是否合意需要实机判断（5.1/5.2）。
- 本 change 只保证「Flutter 内部不再丢手势」。若 macOS 上原生标题栏拖动仍在事件到达 Flutter 之前接管指针，窗口仍会移动——那属于 `macos-tab-drag-window-conflict` 的原生层问题，本 change 无法覆盖。
