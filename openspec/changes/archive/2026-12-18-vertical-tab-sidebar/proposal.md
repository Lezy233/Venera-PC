# Proposal

## Why

桌面端阅读器的标签已经具备独立内容栈、拖动换位、导航历史与快照恢复，但标签栏只有**顶部横向**一种形态：`WorkspaceTabStrip`（`lib/app_shell/workspace/workspace_tab_strip.dart:68`，内部 `ReorderableListView.builder` 在 `:156`）固定在合并顶栏里；侧栏 `NaviPane` 只承载搜索入口、四个导航项（Home / Favorites / Explore / Categories，`desktop_workspace.dart:596`）与书架收藏树，点击导航项走 `_navigateRoot` → `openCurrent`（`desktop_workspace.dart:65,276`），把根页面 **push 进当前标签栈**。

owner 希望参考 Zen Browser 增加**纵向标签栏**：固定入口置顶、普通标签在下可拖动；并顺带做三项相关清理/调整：

1. 五个固定入口（搜索 / 主页 / 收藏 / 发现 / 分类）置顶为按钮组，点击**永远新建**对应根页面的新标签并激活；
2. 删除标签栏右键菜单（`Move left` / `Move right`，现位于 `workspace_tab_strip.dart:373-427`）——它只是 macOS 拖动标签变拖窗口期间「不能拖就点菜单」的临时替代，`ReorderableListView` 可用后已不需要；
3. 侧栏折叠后改为**指针移到窗口左边缘**才展开预览（现在是悬停顶栏侧栏开关 `DesktopBookshelfToggle` 的 `MouseRegion` 触发，`desktop_top_bar.dart:146-147`；预览判定在 `bookshelf_workspace.dart:85,334`），折叠时内容区占满整窗；
4. 竖向模式下**收藏树不再出现在侧栏**，只在收藏标签页内出现。

已与 owner 敲定：固定入口是「按钮」不是常驻标签页（方案 1）；点击永远新建，不复用已有同类型根页面标签；收藏树只在收藏标签页里出现；两种标签栏位置都保留（横向维持现状，新增纵向）。

## What Changes

- 设置「工作区」新增「标签栏位置」偏好：`顶部`（默认，现状）/ `侧边`。切换 MUST NOT 丢失标签集合、顺序、激活标签与各自现场，重启后保持。
- `侧边` 模式：书架侧栏顶部渲染**五个固定入口**（顺序：搜索、主页、收藏、发现、分类，按钮形态，可键盘聚焦），点击 SHALL 新建一个以对应根页面（`search` / `home` / `favorites` / `explore` / `categories`）为首路由的标签并激活；即使已有同类型根页面标签也 MUST 新建。固定入口 MUST NOT 参与重排、MUST NOT 有独立关闭按钮、MUST NOT 被关闭/清理逻辑移除（它们是视图层固定按钮，不占 `WorkspaceRecord.tabs` 条目）。
- 固定入口下方 SHALL 渲染竖向普通标签列表：每项显示标题、激活态与关闭按钮；支持上下拖动换位（沿用 `ReorderableListView` 与既有索引换算），激活标签不因重排改变；始终可见的新建标签按钮；漫画拖入列表仍后台打开；空白区双击新建标签。
- 删除标签栏右键菜单及 `Move left` / `Move right` 菜单项与相关文案。
- `shell/bookshelf-hover-preview`：触发从「指针移入顶栏侧栏开关」改为「指针进入窗口左侧边缘热区」；开关本体悬停不再触发预览；延迟、宽限期、浮层不位移内容、不写偏好、Escape 与焦点返回等既有约束保留。
- `favorites/sidebar-sections`：竖向模式下侧栏不渲染收藏树；收藏标签页内展示分组导航（复用既有窄窗选择器实现）。
- 沉浸阅读时按既有规则隐藏侧栏与竖向标签列表；退出后现场保持。

## Capabilities

### New Capabilities

- `workspace/vertical-tabs`：标签栏位置偏好、竖向标签列表的固定入口与可重排普通标签、沉浸/窄窗下的表现。

### Modified Capabilities

- `shell/bookshelf-hover-preview`：折叠态预览的触发条件由开关悬停改为窗口左边缘热区。
- `workspace/tabs`：「手动调整标签顺序」移除右键菜单入口，改为拖动唯一入口并覆盖竖向拖动。
- `workspace/tab-reorder`：「既有交互不被拖动吞掉」不再保留标签右键菜单，改为断言其不存在。
- `favorites/sidebar-sections`：竖向模式下收藏树只在收藏标签页内呈现（侧栏不渲染）。

## Impact

- 代码：`lib/app_shell/workspace/desktop_workspace.dart`、`lib/app_shell/workspace/workspace_tab_strip.dart`（新增竖向列表组件文件，如 `vertical_tab_list.dart`）、`lib/components/bookshelf_workspace.dart`、`lib/components/navigation_bar.dart`、`lib/components/desktop_top_bar.dart`、`lib/features/settings/app.dart`（工作区分区）。新增库文件必须登记到 `doc/architecture/dependency_baseline.json` 的 `ui_files` / `business_files`，涉及 `check_architecture_dependencies.py` 的 watched 表时同步更新。
- 测试：28 个 workspace/shell 相关测试文件（约 1.1 万行）需按两种位置回归；新增标签栏位置、固定入口、竖向重排、边缘热区与收藏页导航用例。
- 文案：新增用户可见文案（如 `Tab bar position` / `Top` / `Side`）必须 `.tl` 并补 `assets/translation.json` 的 zh_CN、zh_TW。
- 持久化：新增一项本机偏好（建议键 `workspaceTabBarPosition`，值 `top` / `side`，默认 `top`）；不改既有 `bookshelfExpanded` 键与语义，不改 `WorkspaceRecord` 的磁盘版本。
- 不改 `pubspec.yaml` / `pubspec.lock`。

## Out of Scope

- 不做常驻的、有独立状态的固定标签页（owner 否决的方案 2：单例冲突且改变导航/返回语义与快照结构）。
- 不做新标签选择页 / Welcome 页（方案 3）。
- 不做标签 pin / unpin、标签组、标签搜索、横向/纵向之外的第三种位置。
- 不给标签恢复右键菜单或任何等价替代（`Move left/Right` 彻底删除）。
- 不改 `bookshelfExpanded` 偏好键与默认值，不做侧栏宽度拖拽。
- 不改横向标签行既有行为（拖动换位、双击空白新建、窗口拖动区、漫画拖入语义保持）。
