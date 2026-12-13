# Tasks

> 环境：`export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897`，Flutter 用 fvm 3.47.7（`.fvmrc`）。
> 前置：`workspace-navigation-history` 已合入（两者都会改标签行所在文件与壳层接入，顺序不得颠倒）。

## 1. 现状核查

- [ ] 1.1 核对既有重排链路：`_ReorderableTab` 的 72px 阈值与 `onLongPress*` 实现、`DesktopWorkspaceState.reorderTab` → `WorkspaceRecord.reorder` → `_changed()` 持久化；确认目前**没有**右键菜单、没有快捷键、没有可见提示。把行号与结论写入交付说明。验收点：结论可复核；不把「已存在拖动」当成「需求已满足」。
- [ ] 1.2 核对空白区命中：`WorkspaceTabStrip` 行尾 `SizedBox(width: 96)` 不响应双击/拖动；`WorkspaceWindowDragArea` 定义存在但无调用点（死代码）；`workspaceTabPointerOver` 会屏蔽拖动区域。验收点：说明哪些条件会挡住双击/拖动，作为 2.4 拆分的依据。
- [ ] 1.3 核对标签本体命中：`_Tab` 用 `InkWell(onTap: activate)`、关闭按钮在 hover/焦点时才可点；确认双击标签会先激活而不应新建。验收点：给出命中顺序结论。

## 2. 实现

- [ ] 2.1 非拖动入口：先修正 `WorkspaceRecord.reorder` 的槽位语义与 `WorkspaceTabStrip` 右拖的 `reorder(i, i+1)` 空操作（见 design 附录 A），再为标签增加右键菜单（`showMenu` 相对定位，参照 `_AllTabsButton._showMenu`），菜单项 `Move left` / `Move right` 复用既有词条，端点禁用；选择后调用与拖动相同的 `reorder` 回调。验收点：左右拖动都能真正换位；菜单不新增词条；索引换算与拖动一致。
- [ ] 2.2 顺序无副作用：确认 `record.reorder` 不改 `activeId`/`recent`/`routes`，`_RuntimeTab` 以 id 为键保持子树身份；不做额外的「重建标签」动作。验收点：代码层面无新增重建/重载路径。
- [ ] 2.3 空白区背景层：`Expanded` 内改为 `Stack`（底层拖拽+双击背景，上层横向滚动标签），移除或收进背景的行尾 `SizedBox(96)`。验收点：点击标签仍被标签吸收；空白落到底层。
- [ ] 2.4 `WorkspaceWindowDragArea` 启用并扩展：增加可选 `onDoubleTap`（`newTab`），把 `workspaceTabPointerOver` 的屏蔽范围收窄到「仅拖动」，避免悬停标签时双击失效；保留 `workspaceTabDragActive` 时的 `IgnorePointer`。验收点：死代码要么被使用、要么删除，不留未使用声明。
- [ ] 2.5 新建可达：确认 `IconButton(tooltip: 'New tab')` 在所有断点可见；不因新增双击而移除或隐藏。验收点：紧凑宽度与溢出两种布局下按钮存在。
- [ ] 2.6 文案自查：`New tab`、`Move left`、`Move right` 的 zh_CN/zh_TW 均已存在；若新增任何文案（例如菜单标题），必须同时补 `assets/translation.json` 两语言。验收点：新增 key 为 0，或两语言均补齐。

## 3. 测试

- [ ] 3.1 `WorkspaceRecord.reorder` 单元测试：首/尾移动、相邻交换、无效索引、JSON 往返顺序；`activeId` 与 `recent` 不变。验收点：覆盖边界与往返。
- [ ] 3.2 右键菜单 widget 测试：首标签「向左移动」禁用、末标签「向右移动」禁用；移动后顺序与激活标签正确；右键不触发拖动状态（`workspaceTabDragActive` 保持 false）。验收点：三条断言。
- [ ] 3.3 重排现场保护测试：标签 A 有搜索关键词、B 有模拟现场，重排后两者现场不变且无重新请求（fixture 请求计数）。验收点：请求计数为 0 增量。
- [ ] 3.4 持久化测试：重排后触发保存，重建 `WorkspaceRecord`（模拟重启）顺序保持、当前标签保持。验收点：覆盖重启等价，不只断言内存列表。
- [ ] 3.5 双击空白测试：双击空白新建并激活（标签数 +1、新标签 active）；双击标签本体不新建（标签数不变、该标签 active）；空白按下拖动触发 `windowManager.startDragging`（mock 通道计数）。验收点：三条方向各一条。
- [ ] 3.6 回归：`workspace_tabs_test.dart`、`workspace_tab_input_test.dart`、`bookshelf_workspace_test.dart`、`workspace_close_policy_test.dart`（关闭策略）、漫画拖入标签栏用例全绿，零新增 skip。验收点：命令与计数写入交付说明。

## 4. 自检与交付

- [ ] 4.1 `fvm flutter analyze --fatal-infos --fatal-warnings` 保持 0 项（先在 `tool/code_audit` 执行 `dart pub get --enforce-lockfile`）。验收点：0 项。
- [ ] 4.2 `git diff --check` 干净；`pubspec.lock` 零差异；`WorkspaceRecord` JSON 结构零变化。验收点：三项确认。
- [ ] 4.3 编写 `delivery.md`：既有链路结论、改动文件、命令与计数、取舍（双击空白不再最大化窗口）、局限（真实鼠标手感与触控板由 owner 实机验收）。验收点：含以上五节。

## 5. 真实入口验收（待 owner）

- [ ] 5.1 实机：多标签右键左移/右移、端点禁用；长按拖动仍可用；重排后切换标签确认现场未丢失。验收点：与 spec 场景逐条一致。
- [ ] 5.2 实机：双击标签行空白新建标签；双击标签本体只激活；空白区拖动可移动窗口；标签溢出时仍可用「新建标签」按钮。验收点：四种命中各记录一次；同时确认 macOS 双击空白不再最大化窗口（owner 确认接受）。
- [ ] 5.3 真实重启确认标签顺序保持。验收点：重启前后顺序与当前标签一致。
