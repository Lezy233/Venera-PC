# 交付说明

## 1. 既有链路结论（tasks 1.1–1.3）

- **重排存在既有缺陷**：`WorkspaceRecord.reorder` 原为槽位语义（`oldIndex < newIndex` 时 `newIndex -= 1`），而 `WorkspaceTabStrip` 右拖传的是目标位置 `reorder(i, i+1)`，相减后等于 `reorder(i, i)` —— **右移一格恒为空操作，只有左拖有效**。本 change 先统一语义再实现菜单。
- 右键菜单、快捷键、可见提示三项此前均不存在：`workspace_tab_strip.dart` 无 `onSecondaryTap*`，唯一的 `showMenu` 在 `_AllTabsButton`。
- 行尾 `SizedBox(width: 96)`（仅宽度 ≥720 渲染）无任何手势；`WorkspaceWindowDragArea` 全仓零调用点（死代码）；`window_frame.dart` 在标签行存在时不包 `DragToMoveArea`，故整行此前没有窗口拖动区。
- `workspaceTabPointerOver` 写在包住整个 `Expanded` 的 `MouseRegion`，唯一读者是死代码；原样启用会让空白区也 `IgnorePointer`，同时废掉拖动与双击——2.4 因此把屏蔽收窄到「仅拖动」。
- `_Tab` 用 `InkWell(onTap: activate)`，双击只会激活（幂等），不会新建；关闭按钮仅在 `active || hover || focus` 时可点。

## 2. 改动文件

| 文件 | 内容 |
|---|---|
| `lib/foundation/workspace_record.dart` | `reorder` 改为「最终位置」语义：右移 `reorder(i, i+1)`、左移 `reorder(i, i-1)`；越界索引忽略；调用点审计后无需改动 |
| `lib/app_shell/workspace/workspace_tab_strip.dart` | 右键菜单（`showMenu` 相对定位，`Move left`/`Move right`，端点禁用，复用拖动同一 `reorder`）；`Expanded` 内改 `Stack`，底层承接空白双击与按下拖动、上层滚动标签吸收本体点击；删除行尾 `SizedBox(96)`；`workspaceTabPointerOver` 屏蔽收窄到仅拖动；`MouseRegion` 改为包标签 `Row`（`deferToChild`）以让空白命中落到底层 |
| `test/app_shell/workspace_record_test.dart` | reorder 单测 4 条（首→尾/尾→首/相邻往返/无效索引/JSON 往返） |
| `test/app_shell/workspace_tab_strip_test.dart`（新增） | 右键菜单 3 条（端点禁用、移动后顺序与激活、右键不激活不拖动） |
| `test/app_shell/workspace_tab_reorder_lifecycle_test.dart`（新增） | 现场保护、重启持久化、双击/拖动命中 3 条 |

`window_frame.dart` **零改动**：标签行已承接窗口拖动，无标签时的 `DragToMoveArea` 兜底分支保持不变；再包一层会与标签点击/双击抢手势。

## 3. 关键取舍

1. **统一语义放在 record，而不是在调用方补偿**：改 `record` 只定义一次，两个方向和未来的菜单都自然成立；若改调用方，右移要写成 `reorder(i, i+2)`，菜单任务会继承同样的心智负担且很容易再写错。
2. **背景层被标签层吞掉命中的坑**：`MouseRegion(opaque: false)` 包整层会让 `RenderMouseRegion.hitTest` 返回 false，背景 `Stack` 反而收不到指针。最终改为「`MouseRegion` 只包标签 `Row` + `deferToChild`」。
3. **双击空白不再最大化窗口**：`window_frame` 的双击最大化被标签行的拖拽区接管，这是引入窗口拖动区的必然代价，已写入 tasks 4.3 的取舍项，由 owner 在 5.2 确认接受。

## 4. 命令与计数

- `fvm flutter analyze --fatal-infos --fatal-warnings` → **No issues found（0 项）**
- `test/app_shell` 全目录 → **128 通过 / 0 失败 / 0 跳过**
- 新增用例：`workspace_record_test` 8（4 旧 + 4 新）、`workspace_tab_strip_test` 3、`workspace_tab_reorder_lifecycle_test` 3
- 定向回归：`workspace_tabs` 1 + `workspace_tab_input` 2 + `bookshelf_workspace` 1 + `workspace_close_policy` 2 + `workspace_tab_strip` 3 = **9 通过 / 0 失败 / 0 跳过**
- `git diff --check` 干净；`pubspec.lock` 零差异；`WorkspaceRecord` JSON 结构零变化；新增用户可见文案 0 条

## 5. 局限

- 真实鼠标手感（长按 72px 阈值、拖动与双击的区分、窗口拖动是否打架）只能实机验收（tasks 5.1–5.3）。
- 双击空白不再最大化窗口是刻意取舍；若 owner 不接受，需要把最大化绑到别的手势上，另立 change。
- 标签溢出时「新建标签」按钮的可见性由既有断点逻辑保证，本轮未改动；5.2 需要实机确认溢出态。
