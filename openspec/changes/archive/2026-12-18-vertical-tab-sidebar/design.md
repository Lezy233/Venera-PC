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

## 补充（2026-12-18 验收打回）

### A. Linux 与 macOS 侧边模式隐藏顶栏

- niri 不提供服务端装饰（SSD），无法依赖合成器画标题栏；因此侧边标签栏模式下 Linux 与 macOS 一样隐藏自绘的窗口顶栏（`WindowFrame` 不再预留 36px 顶部，也不绘制顶栏），内容从 y=0 开始。
- 侧边栏顶部承载：后退、前进、侧边栏开关；markdown 拖窗区。macOS 额外为原生红绿灯预留顶部占位（横向沿用 `macTrafficLightsWidth`，纵向按 `titleBarHeight` 内边距），红绿灯天然落在侧边栏顶部区域。
- Windows 保留现有顶栏（自定义窗口按钮 + 拖窗区），因为其窗口按钮与拖动依赖自绘顶栏。
- 控件显隐与侧栏状态绑定：`expanded` 或悬停预览可见时显示；折叠且无预览时隐藏（与 10.2 红绿灯显隐同源）。

### B. macOS 原生红绿灯显隐

- 新增原生通道（建议并入 MainFlutterWindow 的 `FlutterMethodChannel`，方法名 `setTrafficLightsVisible(bool)`）：Swift 侧对 `standardWindowButton(.closeButton/.miniaturizeButton/.zoomButton)` 设 `isHidden`。
- Dart 侧在 macOS 侧边模式下监听「侧栏可见（expanded 或预览可见）」，变化时调用；切回顶部标签栏时调用可见=true。
- 注意：红绿灯隐藏后窗口关闭/最小化仍可通过 ⌘W/⌘Q/菜单；窗口拖动仍靠 `windowManager.startDragging()`（`isMovable = false` 保持）。

### C. 拖拽标签期间预览保持

- `BookshelfWorkspace` 监听 `workspaceTabDragActive`（`workspace_tab_strip.dart` 的全局 notifier）；拖拽进行中取消/不执行隐藏计时器（`_schedulePreviewHide` 与隐藏回调都检查），拖拽结束（false）后重新按 `_pointerOnPreview`/`_triggerClaimsActive` 走宽限期规则。

### D. 阅读器排除导航手势

- `TrackpadSwipeDetector._start` 改为 `_tracking = widget.enabled() && !widget.isReaderRoute()`；`_update` 再次防御（路由可能在手势中切到 reader）；这样阅读页内不会显示方向指示器/动画，也不会进入 `_evaluate`。`_evaluate` 保留 `isReaderRoute()` 兜底。

## 补充二（2026-12-18 验收打回第二轮）

### E. 边缘热区加宽

- `AppSizes.sidebarEdgeHotZoneWidth` 8 → 16 逻辑像素；热区只监听 hover 不拦截内容，延迟/宽限期不变。

### F. 预览不因点击自动收起

- 删除 `BookshelfPreviewActivationDismiss` 的「点击即隐藏预览」行为：移除 `onActivated` 触发 `_hidePreviewNow` 的路径（组件可移除或改为空壳）。
- 预览的收起只由：指针移出面板经宽限期、Escape、不满足显示条件（compact/expanded/immersive）触发；点击新建/关闭/切换标签/导航/搜索/设置后不再收起，只要指针仍在面板内。
- 注意「移动端/窄窗覆盖层」语义不受影响；横向模式的旧「点击导航即关预览」断言改为「保持」并补测。

### G. 竖向列表：顶部新建与左下角设置

- `VerticalTabList` 结构调整：① 顶部第一项为「新建标签」按钮（始终可见）→ ② 固定入口行 → ③ 普通标签列表 → ④ 底部左下角「设置」按钮（icon 靠左），由 `DesktopWorkspace` 传入 `onOpenSettings`（`_showSettings`：`openCurrent(WorkspaceRouteRecord(kind: settings))`）。
- 设置入口此前在 `sideNavigation` 替换掉 `buildBookshelfNavigation` 后丢失，本轮补回并固定在侧栏左下角。

## 补充三（2026-12-18 验收打回第三轮）

### H. 拖拽保持必须覆盖放下动画直到 onReorder

- Flutter 3.47.7 `SliverReorderableList` 的 `_DragInfo._proxyAnimation` 反向动画 250ms，`_dropCompleted()` 才调 `onReorder`。
- 现状 `workspaceTabDragActive=false` 写在 `vertical_tab_list.dart` 的 Listener `onPointerUp/onPointerCancel`（指针一松就写）→ `BookshelfWorkspace._handleTabDragActiveChanged` 调 `_syncPreviewFromTriggers` → `_schedulePreviewHide` 160ms 定时 → 预览卸载 → 列表 dispose → `onReorder` 永远不执行。这同时解释了「松手时侧栏收起 + 标签没换位」。
- 修法：`VerticalTabList` 改为拖拽中保持 active，`onReorder` 执行完才清；无位移点击/取消走兜底释放定时（>250ms）。释放时记录放下指针全局坐标，`BookshelfWorkspace` 判断是否落在预览矩形内：在则保持预览（并监听后续指针移动/悬停，移出再收），不在则按既有宽限期收起。

### I. Linux GTK CSD 缩放边与 niri 冲突

- 现象：niri 下拖窗口左右边缘能改窗口宽高（niri-stage 实测：窗口宽 762，指针在 x=764 起拖 → 898），且左边缘被缩放边占掉，影响侧栏悬停热区。
- 根因：`linux/my_application.cc` 在 Wayland 上 `use_header_bar=TRUE` 调 `gtk_window_set_titlebar(GtkHeaderBar)`，GTK 据此创建 CSD 阴影/隐形缩放边（窗口 geometry 外的 margins）；niri FAQ 说明这类 margins 属于 window-initiated resize，会被识别为拖边缩放（`prefer-no-csd` 只会让客户端省掉 CSD，GTK 此处仍创建了 header bar）。
- 修法：去掉 GtkHeaderBar 创建与 `gtk_window_set_titlebar`，仅 `gtk_window_set_title(window, window_title)` + `gtk_window_set_decorated(window, FALSE)`；应用外壳完全由 Flutter `WindowFrame` 绘制。niri 自带的 Mod+右键交互缩放仍可用（走 niri resize_edges_under + ResizeGrab），不依赖 CSD margins。
- 验证：niri-stage 启动 debug 构建，拖左右边缘断言 `niri msg --json windows` 的 `window_size` 不变；左边缘 hover 显示预览。

### J. Q 卡残留：VirtualWindowFrame 的 DragToResizeArea

- Q 卡在 niri-stage 复核时发现 `lib/components/window_frame.dart` 的 Linux `VirtualWindowFrame` 仍包裹 `DragToResizeArea`（8px 边缘，`onPanStart → windowManager.startResizing`），实测贴边 x≈5 处仍偶发触发一次窗口缩放；这 8px 正是「抢走」左边缘侧栏热区的部分。
- 二次修复：移除 `VirtualWindowFrame.build` 的 `DragToResizeArea` 外壳，仅保留 `Padding` + 虚拟边框（圆角/阴影）与原有内边距；窗口尺寸完全交给合成器（niri 用 Mod+右键）。边缘不再注册缩放 `MouseRegion`/`GestureDetector`。
