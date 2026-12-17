# Design

## Context

- 标签模型：`WorkspaceRecord.tabs` 是 `WorkspaceTabRecord` 列表（每项有独立路由栈与 `id`），激活标签由 `activeId` 决定；`reorder` 接收最终位置（见 `workspace/tab-reorder`）。运行时标签实例保存在 `DesktopWorkspaceState._tabs`，`WorkspaceTabStrip` 只是同一份记录的另一种渲染。
- 横向标签行：`WorkspaceTabStrip`（`workspace_tab_strip.dart:68`）位于合并顶栏（`inline: true`），由 `DesktopWorkspaceState._buildWorkspaceTabs` 交给 chrome（`desktop_workspace.dart:49-62`）；带 `ReorderableListView`（`:156`）与右键菜单（`:294-430`）。
- 侧栏：`NaviPane` 的 `paneItems` 四个（Home/Favorites/Explore/Categories）+ `Search` 入口 + 收藏树；`_navigateRoot`（`desktop_workspace.dart:276`）把导航根页面 push 进**当前**标签栈；窄窗已有分组选择器（`favorites/sidebar-sections`）。
- 折叠态预览：`DesktopBookshelfToggle` 的 `MouseRegion` 写 `bookshelfPreviewPointer`（`desktop_top_bar.dart:146-147`），`BookshelfWorkspace` 汇总指针/焦点后显示浮层（`bookshelf_workspace.dart:85,334`）。
- 设置页已有 `Workspace` 分区（`lib/features/settings/app.dart:55`）。

## Decisions

### 1. 固定入口用「按钮」不用常驻标签页（方案 1 胜出）

讨论过三种方案：

- **方案 1（采用）**：侧栏顶部五个按钮，点击**新建**对应根页面标签并激活。
- 方案 2（否决）：五个常驻标签页，各自持状态；从收藏点漫画时改开新标签。否决理由：pin 天然单例，无法同时开两个收藏界面；把「收藏点漫画」改成开新标签会改变全局导航/返回语义（原本返回能回收藏），并牵动快照结构与大量既有测试。
- 方案 3（否决）：新标签先给选择页（Welcome/Start）。否决理由：本应用已有 Home 作为天然起始页，多一步选择是负担。

结论：固定入口是视图层按钮组，**不进入 `WorkspaceRecord.tabs`**，因此不参与拖动、关闭、快照恢复；点击行为是 `openBackground(kind, activateNow: true)`（永远新建），即使已有同类型根页面标签也新建——这正好解决「同时开两个收藏界面」的需求（点两次即可）。

### 2. 竖向标签列表与横向共用同一份工作区记录

- 新增展示组件（建议 `lib/app_shell/workspace/vertical_tab_list.dart`），入参沿用 `record / activate / close / newTab / reorder / visited / openBackground`，与横向 strip 保持相同语义。
- 结构：`Column` →（固定入口区，非滚动）→（`Expanded` 内的 `ReorderableListView.builder`，仅普通标签）→（底部始终可见的新建标签按钮）。固定入口区不放进 `ReorderableListView`，因此不存在与普通标签混排/拖入的索引换算问题；`onReorder` 仍用既有 `newIndex > oldIndex ? newIndex - 1 : newIndex` 约定后交给同一个 `reorderTab`。
- 新建标签按钮固定列表底部（对应横向「入口始终可达」）；列表下方空白区双击新建沿用横向语义。

### 3. 位置偏好与切换

- 设置键 `workspaceTabBarPosition`，取值 `top`（默认，现状）/ `side`；不需要改 `WorkspaceRecord` 版本。
- 两种位置共用 `_tabs`/`record`，切换只是换渲染组件：横向模式下顶栏渲染 `WorkspaceTabStrip`，竖向模式下顶栏不再渲染标签（保留拖窗空白区、后退/前进、搜索框、窗口控制），侧栏顶部改为固定入口 + 竖向标签列表。
- 顶栏去掉标签后，剩余空白仍是 `WorkspaceWindowDragArea`（拖窗/双击新建按既有规则处理，`workspace/tab-drag` 的契约不依赖标签在顶栏）。

### 4. 竖向模式的侧栏内容与收藏树

- 侧栏顶部 = 五个固定入口（搜索、主页、收藏、发现、分类）→ 普通标签列表。竖向模式下侧栏不再渲染书架收藏树。
- 收藏树改由收藏标签页内的**分组导航选择器**呈现，复用既有窄窗选择器（`favorites/sidebar-sections` 已有「窄窗选择器」实现与一致状态记忆），保证折叠状态、当前项标记与键盘行为与侧栏一致；`FavoritesPage` 在竖向模式下显示该选择器。
- 窄窗（compact）下侧栏本就是覆盖式，竖向模式下覆盖层内容同样显示固定入口 + 标签列表（不再显示收藏树）。

### 5. 边缘热区触发预览

- 触发条件改为「指针进入窗口左边缘热区」：热区为窗口左侧 `AppSizes` 中新增的 `sidebarEdgeHotZoneWidth`（初值 8 逻辑像素，需登记 token），进入后沿用现有进入延迟（≤300ms，`AppMotion` tick）显示浮层预览；指针离开面板经既有宽限期后关闭。
- 开关 `DesktopBookshelfToggle` 的悬停**不再**触发预览（点击开关仍切换固定展开/收起；键盘焦点在开关上仍可打开预览以保留无障碍等价）。
- 仅宽窗口 + 已收起 + 非沉浸时生效；compact 覆盖层与固定展开不变；预览不位移内容区、不写 `bookshelfExpanded`。
- 需要处理：热区命中测试不拦截内容区指针（`HitTestBehavior` 用 hover 监听而非拦截点击）；横向与竖向标签模式都生效。

### 6. 删掉标签栏右键菜单

- 删除 `workspace_tab_strip.dart` 的 `onSecondaryTap`/`_showMenu`/`Move left`/`Move right` 相关代码、菜单枚举与样式，以及对应测试断言；`workspace/tabs` 与 `workspace/tab-reorder` 的规格同步改写为「拖动是唯一重排入口、不得出现右键菜单」。
- 竖向列表同样不提供右键菜单。

### 7. 授权与规则

- 架构：新增 lib 文件需登记 `doc/architecture/dependency_baseline.json` 的 `ui_files` / `business_files`；若新增组件从 `features` 引用，按现有边界规则不得越过 allowlist（竖向列表位于 `app_shell`，不要反向 import `features/`）。
- 文案：`Tab bar position`、`Top`、`Side` 等新 key 走 `.tl`，补 zh_CN/zh_TW。
- 测试：新增 `test/app_shell/workspace_vertical_tabs_test.dart`（固定入口、竖向重排、切换保持现场）与 `test/app_shell/bookshelf_edge_hover_test.dart`（边缘热区、开关不触发）；改既有断言者逐条在 tasks 里列明。
