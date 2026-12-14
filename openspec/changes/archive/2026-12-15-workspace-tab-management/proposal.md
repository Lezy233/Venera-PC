# Proposal

## Why

两个 owner 需求都落在「工作区标签行」这一处：

1. **手动更改标签页顺序**：代码里其实已有长按拖动重排（`_ReorderableTab`：长按后左右移动 72px 换位，`WorkspaceRecord.reorder` 落库）。但它没有任何可见入口提示，也没有非拖动操作路径，用户（含 owner）不知道存在，或不愿用长按拖动；从「功能不存在」的角度提出的需求，本质是**可发现性与键盘可达性缺口**。
2. **双击标题栏空白处新建标签**：标题行末尾留了 96px 空白区（非紧凑宽度下），`WorkspaceWindowDragArea` 组件已写好却没有任何调用点；该空白区当前既不能拖动窗口，也没有双击行为。owner 要求双击空白新建标签（浏览器惯例）。

两件事共用 `workspace_tab_strip.dart` 与标签行命中结构，合并成一个 change 可以避免并行改动踩踏。

## What Changes

- 保留既有长按拖动重排；新增**非拖动入口**：标签右键菜单「向左移动 / 向右移动」（复用既有 `Move left` / `Move right` 词条），在首/尾位置对应项禁用。
- 顺序调整 MUST NOT 改变标签身份、各标签现场与当前激活标签（除顺序外无副作用），并沿用既有工作区持久化，重启后顺序保持。
- 标题栏空白区（标签行末尾及标签右侧剩余空白）支持双击新建并激活标签；双击标签本体 MUST NOT 新建标签。
- 空白区同时恢复窗口拖动能力（启用既有 `WorkspaceWindowDragArea` 或在等价位置提供拖拽区），删除死代码或让其真正被使用。
- 标签溢出/窄窗口没有空白区时，新建标签仍 MUST 通过可见的「新建标签」按钮可达（MUST NOT 把新建能力只挂在双击上）。
- 新增回归：重排的身份/现场/激活不变与重启保持、右键菜单端点禁用、双击空白新建、双击标签不新建、空白区仍可拖动窗口、溢出不丢新建入口。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `workspace/tabs`: 追加「手动调整标签顺序（拖动 + 非拖动入口）」与「双击标题栏空白新建标签」两类要求；既有标签身份、返回关系、关闭策略、启动恢复与后台资源要求不变。

## Impact

- 影响 `lib/app_shell/workspace/workspace_tab_strip.dart`（标签命中结构、右键菜单、空白拖拽/双击区）、`lib/app_shell/workspace/desktop_workspace.dart`（`newTab` 传递/重排回调复用）、可能触及 `lib/components/window_frame.dart` 的标签行接入方式。
- 测试影响：`test/app_shell/workspace_tabs_test.dart`、`workspace_tab_input_test.dart`、`workspace_record_test.dart`、`bookshelf_workspace_test.dart`（标签行在壳层中的命中）。
- 文案：复用 `New tab`（zh_CN「新建标签」/zh_TW「新增分頁」）、`Move left`（向左移动/向左移動）、`Move right`（向右移动/向右移動）；预计不新增词条。
- 不改 `pubspec.yaml`/`pubspec.lock`；不改 `WorkspaceRecord` JSON 结构（顺序本就在 `tabs` 数组里）。

## Out of Scope

- 不做标签分组、标签固定（pin）、跨窗口拖动、标签栏换行布局。
- 不改标签关闭策略（最近浏览 / 右 / 左）与「全部 N」列表行为。
- 不为双击空白新增「系统窗口缩放」的替代入口（macOS 交通灯区域与窗口菜单仍可缩放窗口）。
- 不改标签行高度、宽度与视觉 token。
