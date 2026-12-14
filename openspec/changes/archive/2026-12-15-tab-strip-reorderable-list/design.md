# Design

## 1. 现状

```
Expanded
└─ Stack
   ├─ WorkspaceWindowDragArea(blank)        // 背景层：拖动窗口 + 双击新建
   └─ SingleChildScrollView(horizontal)     // 前景层：横向滚动
      └─ MouseRegion                        // hover 标记
         └─ Row
            └─ _ComicDropTarget × N
               └─ _ReorderableTab           // 长按 + 72px 阈值手写重排
                  └─ _Tab(InkWell)
```

三套手势在同一区域竞争：横向滚动、长按重排、漫画 DragTarget；macOS 还有原生标题栏拖动。

## 2. 目标结构

```
Expanded
└─ Stack
   ├─ WorkspaceWindowDragArea(blank)
   └─ ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        onReorder: (oldIndex, newIndex) => reorder(oldIndex, toFinal(newIndex, oldIndex)),
      )
        └─ itemBuilder → _ComicDropTarget
             └─ ReorderableDragStartListener(index: i, child: _Tab(...))
```

- 拖动把手 = 整个标签（`ReorderableDragStartListener` 包住 `_Tab`），按下即拖，不需要长按。
- `onReorder` 的 `newIndex` 是「插入槽位」（0..length），需要换算成 `WorkspaceRecord.reorder` 的「最终位置」：`newIndex > oldIndex ? newIndex - 1 : newIndex`。
- 右键菜单挂在 `_Tab` 的 `onSecondaryTapUp`，与拖动把手并存（`ReorderableDragStartListener` 只认主键拖动）。

## 3. 风险与对策

| 风险 | 对策 |
|---|---|
| `ReorderableListView` 自带滚动，与背景层的窗口拖动区争抢 | 背景层仍是 Stack 底层；标签项本身不透传，空白处才落到背景 |
| 漫画拖入（`_ComicDropTarget`）与拖动把手嵌套冲突 | 保持 `DragTarget` 在外、`ReorderableDragStartListener` 在内；用现有用例验证 |
| 拖动期间误触窗口拖动 | 保留 `workspaceTabDragActive` 标记，背景层据此 `IgnorePointer` |
| 现有测试按旧结构断言 | 行为断言不变，只调整查找方式；若必须改断言，需在 delivery 说明原因 |
| macOS 上原生拖动仍可能抢手势 | 本 change 只保证「Flutter 内部不再丢手势」；原生那条由 `macos-tab-drag-window-conflict` 跟进 |

## 4. 验收

- 拖动重排：左右都能换位、松手落位、顺序持久化。
- 现场不丢：重排后两个标签的搜索关键词/模拟现场不变，零增量请求。
- 右键菜单、双击空白新建、空白拖动窗口、漫画拖入均不回归。
- 实机：macOS 与 Linux 各拖一次，标签跟手、窗口不动。
