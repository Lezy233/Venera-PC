# Design

## Context

设计契约对齐（`design-spec.md`）：标签行属合并工作区顶栏（§4、§7.1），不得新增第二套标题栏；右键菜单用既有 `showMenu` 样式，图标/文字尺寸沿用壳层 token（§2.5、§2.7），不新增硬编码颜色或尺寸。

标签行（`WorkspaceTabStrip`，`inline: true` 时作为合并工作区顶栏的一部分）：

```
DragTarget<WorkspaceComicDrag>
  FocusTraversalGroup
    DecoratedBox -> Material -> Container(height)
      Row(
        Expanded(
          MouseRegion(onEnter/Exit 设置 workspaceTabPointerOver)
            SingleChildScrollView(horizontal)
              Row([每标签 _ComicDropTarget -> _ReorderableTab -> _Tab], SizedBox(8))
        ),
        _AllTabsButton,
        IconButton(New tab, onPressed: newTab),
        if (!compact) SizedBox(width: 96),
      )
```

- `_ReorderableTab`：`GestureDetector` 的 `onLongPressStart/MoveUpdate/End`，水平位移超过 72px 调用 `widget.reorder(index, index ± 1)`；`workspaceTabDragActive` 供 `WorkspaceWindowDragArea` 屏蔽拖动。
- `reorder` 回调最终到 `DesktopWorkspaceState.reorderTab` → `record.reorder(old, new)` → `_changed()`（防抖持久化）。
- `WorkspaceWindowDragArea`（同文件）用 `DragToMoveArea` 包 child，并在标签拖动/指针悬停标签时 `IgnorePointer`；**当前没有任何调用点**，`SizedBox(width: 96)` 是纯空白，既不能拖窗口也不响应双击。
- `_AllTabsButton` 已演示了在本行内用 `showMenu` 的写法（自定义位置的弹出菜单，避免 `PopupMenuButton` 自己找 Navigator）。

## Decisions

### 1. 顺序：保留长按拖动，补非拖动入口

长按拖动保留（它已实现、已持久化，且有 `_ComicDropTarget` 共存约束：直接按下拖动会与「把漫画拖到标签上打开」冲突）。新增右键菜单：

- 在 `_Tab` 外再包一层 `GestureDetector(onSecondaryTapDown)` 或复用组件库 `onSecondaryTap`（`components/gesture.dart` 已暴露该回调）；
- 菜单项：`Move left` / `Move right`，`index == 0` / `index == last` 时对应项 `enabled: false`；
- 选中后调用 `reorder(index, index + 1)` 或 `reorder(index, index - 1)`（与拖动同一回调，复用 `WorkspaceRecord.reorder` 的索引换算）；
- 菜单用 `showMenu` + 相对位置（照 `_AllTabsButton._showMenu` 的写法），避免 `PopupMenuButton` 解析到错误 Navigator。

不做「按下即拖动」：会让单击激活与拖拽产生 300ms 级歧义，并与漫画拖放冲突；不做快捷键重排（菜单本身可键盘操作，足够可达）。

### 2. 顺序调整的边界

`WorkspaceRecord.reorder` 只重排 `tabs` 列表，`activeId`、`recent`、每个 `WorkspaceTabRecord.routes` 都不动；`_RuntimeTab` 以 `record.id` 为键，`setState` 后行顺序变化而子树身份不变。验收要断言：标签标题顺序变化、当前激活标签不变、各标签现场（例如搜索关键词）不变、重启后顺序保持。

### 3. 空白区：用 Stack 让「背景」可命中

把 `Expanded` 的内容改为：

```
Expanded(
  child: Stack(
    fit: StackFit.expand,
    children: [
      // 背景：拖动窗口 + 双击新建标签
      WorkspaceWindowDragArea(
        onDoubleTap: newTab,
        child: const SizedBox.expand(),
      ),
      // 前景：横向滚动标签（只占据标签自身与 8px 尾随空隙）
      MouseRegion(
        onEnter/Exit: 维持 workspaceTabPointerOver,
        child: SingleChildScrollView(horizontal, child: Row(tabs...)),
      ),
    ],
  ),
)
```

命中顺序：标签与其关闭按钮在上层（`InkWell`/`IconButton` 吸收点击），空白落到底层背景 → 双击新建、按下拖动窗口。`MouseRegion` 的 enter/exit 仍需保留，但 `workspaceTabPointerOver` 只应屏蔽「窗口拖动」，不应屏蔽双击——实现时把 `workspaceTabPointerOver` 从 `WorkspaceWindowDragArea` 的阻塞条件里拆出去，或者只在 `onPanStart` 前后检查标签拖动状态。

`WorkspaceWindowDragArea` 增加可选 `onDoubleTap`：现有实现把 child 包进 `DragToMoveArea`，需要换成同时支持双击与拖动的手势组合（`GestureDetector(onDoubleTap: ..., onPanStart: () => windowManager.startDragging())`），并保留 `workspaceTabDragActive` 时的 `IgnorePointer`。注意 `DragToMoveArea` 自带「双击最大化」（`window_manager` 0.5.2 的实现），本 change 用自有手势后，空白区双击将**新建标签**而非最大化窗口；窗口最大化仍可从交通灯/窗口菜单/系统快捷键获得。

另外把行尾 `SizedBox(width: 96)` 移除或收进背景层：它现在只是死了的空白，保留在前景会挡住背景的双击。

### 4. 标签本体不参与双击新建

标签的 `_Tab` 已有 `InkWell(onTap: activate)`；双击标签会先触发两次 tap（激活），但不会命中背景层，因此不会新建标签。测试要显式断言这条（避免 Stack 顺序写反）。

### 5. 溢出与紧凑宽度

标签溢出（横向滚动铺满）时背景层被滚动层覆盖，双击不可用；紧凑宽度下 96px 空白不渲染。这两种情况下新建标签 MUST 仍通过既有 `IconButton(tooltip: 'New tab')` 完成——该按钮就在同一行、始终可见。不新增额外入口，也不为了保留双击去压缩标签宽度。

### 6. 测试策略

- `workspace_record_test.dart`：`reorder` 的边界（首/尾、相邻交换、无效索引）与 JSON 往返顺序。
- `workspace_tabs_test.dart` / 新增标签行测试：右键菜单项启用/禁用；菜单移动后顺序与激活标签；双击空白创建并激活；双击标签不新建；拖动窗口手势仍能触发（可用 `window_manager` 通道 mock 计数 `startDragging`）。
- 壳层回归：标签行在真实顶栏（`inline: true`）与书架工具栏两种宿主下命中一致。

## Risks / Trade-offs

- [双击空白不再最大化窗口（macOS 系统偏好）] → owner 明确要求双击新建标签；窗口缩放仍可从交通灯、窗口菜单与系统快捷键获得。写进 Risks 并由 owner 验收确认。
- [Stack 层次写反会把点击吞进背景] → 测试断言「单击标签激活」「点关闭按钮关闭」不受影响。
- [右键菜单与长按拖动同时存在可能互相干扰] → 右键是 `onSecondaryTap`，长按是主键长按，互不重叠；补一条「右键后不触发拖动状态」断言。
- [空白天区在标签很多时消失] → 明确由「New tab」按钮兜底，MUST NOT 依赖双击作为唯一入口。

## Migration Plan

无数据迁移。`WorkspaceRecord` 结构不变；仅新增 UI 入口与命中层。回滚只需移除菜单项与背景层，拖动重排与持久化仍在。

## 附录 A：2026-12-14 现状核查（tasks 1.1–1.3）

- **重排存在既有缺陷**：`WorkspaceRecord.reorder` 是槽位语义（`oldIndex < newIndex` 时 `newIndex -= 1`），而 `WorkspaceTabStrip` 右拖调用的是 `reorder(i, i+1)`，相减后等于 `reorder(i, i)` → **右移一格是空操作**；只有左拖有效。§2.1 的右键菜单若沿用同一调用方式，会继承该缺陷。
  - 处置：本 change 必须先统一 reorder 语义并修正两处调用，再实现菜单；否则菜单「向右移动」点了没反应，验收会直接失败。
- 右键菜单、快捷键、可见提示：三项均确认**不存在**（`workspace_tab_strip.dart` 无 `onSecondaryTap*`，唯一 `showMenu` 在 `_AllTabsButton`）。
- 行尾 `SizedBox(width: 96)`（仅宽度 ≥720 渲染）无任何手势；`WorkspaceWindowDragArea` 全仓零调用点（死代码）；`window_frame.dart` 在标签行存在时不包 `DragToMoveArea`，故整行目前没有窗口拖动区。
- `workspaceTabPointerOver` 写在包住整个 `Expanded` 的 MouseRegion，唯一读者是死代码；原样启用会让空白区也 `IgnorePointer`，同时废掉拖动与将加的 `onDoubleTap`——§2.4 必须拆分阻塞条件。
- `_Tab` 用 `InkWell(onTap: activate)`，双击只会激活（幂等），不会新建；关闭按钮仅在 `active || hover || focus` 时可点。
- 词条 `Move left` / `Move right` / `New tab` / `Close tab` 在 zh_CN 与 zh_TW 均已存在。
