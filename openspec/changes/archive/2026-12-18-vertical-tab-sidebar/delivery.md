# Delivery — vertical-tab-sidebar

> 状态：实现完成，待 owner 实机验收（tasks.md §9）。分支 `dev`。
> 提交链：`503e25a`（核查）→ `56f3baf`（§6 删菜单）→ `f5eb69d`（§2 位置偏好）→ `f1d80d8`（§3 竖向列表）→ `4d7718a`（§5 边缘热区）→ `91a0774`（§4 侧栏整合）→ `738cefe`（§7.1 测试）→ `da38f70`（§7.2–7.3 测试）→ 本提交（§7.4/§8 + delivery + README 修订）。

## 改动文件

- 新增 `lib/app_shell/workspace/vertical_tab_list.dart`：竖向标签列表组件（固定入口 + 可重排普通标签列表 + 新建按钮/空白双击/漫画拖入）。
- `lib/app_shell/workspace/desktop_workspace.dart`：读取/监听 `workspaceTabBarPosition`，按位置切换顶栏横向标签行与渲染路径。
- `lib/app_shell/workspace/workspace_tab_strip.dart`：删除标签右键菜单链路（`_Tab.onSecondaryTap`、`_TabState.onSecondaryTapUp`、`_TabMenuAction`、`_showTabMenu`），保留 `_menuAnchor` 与 `_AllTabsButton._showMenu`。
- `lib/components/bookshelf_workspace.dart` / `bookshelf_preview.dart` / `desktop_top_bar.dart`：预览改由窗口左边缘热区触发，开关悬停不再写 `bookshelfPreviewPointer`（焦点触发保留）。
- `lib/components/navigation_bar.dart`：侧栏接入竖向标签内容。
- `lib/features/favorites/favorites_page.dart` / `local_favorites_page.dart` / `network_favorites_page.dart` / `side_bar.dart`：竖向模式收藏页内显示分组导航选择器，侧栏不渲染收藏树。
- `lib/features/settings/app.dart`：设置「工作区」新增「标签栏位置」选项。
- `lib/foundation/application_preferences.dart`：新增 `WorkspacePreferences.tabBarPosition`（`ChoicePreference('workspaceTabBarPosition', 'top', ['top', 'side'])`）。
- `lib/design_system/tokens.dart`：新增 `AppSizes.sidebarEdgeHotZoneWidth = 16`（§11.1 由 8 加宽）。
- `assets/translation.json`：新增 `Tab bar position` / `Top` / `Side` 双语文案；删除仅被右键菜单使用的 `Move left` / `Move right`。
- `doc/architecture/dependency_baseline.json`：登记 `app_shell/workspace/vertical_tab_list.dart` 到 `ui_files`。
- 测试：新增 `workspace_vertical_tabs_test.dart`（18 项，覆盖 §7.1 场景）、`vertical_tab_list_test.dart`（6 项）、`workspace_vertical_sidebar_test.dart`（3 项）；修改 `bookshelf_hover_preview_test.dart`、`desktop_top_bar_test.dart`、`workspace_tab_strip_test.dart`、`workspace_tab_reorder_lifecycle_test.dart`、`workspace_settings_test.dart`、`application_preferences_test.dart`、`sidebar_sections_test.dart`。
- `README.md` / `README.en.md`：删除已不存在的标签右键菜单描述（实现与文档对齐）。

## 位置偏好键与默认值

- 键：`workspaceTabBarPosition`
- 取值：`top`（默认）/ `side`
- 非法或缺失回退 `top`；设置入口：「设置 → 工作区 → 标签栏位置」。
- `WorkspaceRecord` 磁盘格式与版本（1）零变化；切换位置不改变 `tabs` / `activeId` / 各标签路由栈与现场。

## 固定入口与竖向列表行为

- 固定入口（顺序：搜索、主页、收藏、发现、分类）位于侧栏顶部，按钮可键盘聚焦，点击调用 `openBackground(root kind, activateNow: true)` **永远新建**并激活对应根页面标签（`search`/`home`/`favorites`/`explore`/`categories`）；不进入 `WorkspaceRecord.tabs`，无关闭按钮、不可拖动。
- 竖向普通标签列表：`ReorderableListView.builder`，标题复用 `workspaceTitle`，带激活态与关闭按钮；上下拖动换位按 `newIndex > oldIndex ? newIndex - 1 : newIndex` 换算后调用同一 `reorderTab`；底部始终可见新建标签按钮；空白区双击新建；漫画拖入走 `openBackground` 后台打开；无右键菜单；不使用 `WorkspaceWindowDragArea`；宽度沿用 `AppSizes.bookshelfWidth`。
- 竖向模式侧栏不渲染收藏树，收藏分组导航由收藏标签页内的分组导航选择器呈现（复用既有窄窗选择器，状态共享）；窄窗覆盖层同样显示固定入口+竖向列表；沉浸阅读隐藏侧栏与竖向标签列表；顶栏去掉横向标签行后剩余空白仍由 `WorkspaceWindowDragArea` 承接拖窗与双击新建。
- 横向模式保持现状（除已删除的右键菜单与边缘触发的预览）。

## 边缘热区参数

- 热区宽度：`AppSizes.sidebarEdgeHotZoneWidth = 16` 逻辑像素（窗口左侧边缘；§11.1 加宽，延迟与宽限期不变）。
- 进入延迟：沿用现有预览延迟 `AppMotion.fast`（160ms，≤300ms 要求）；离开面板经既有宽限期关闭。
- 热区仅 hover 监听，不拦截内容区点击/拖动/滚动；悬停顶栏侧栏开关不再触发预览；键盘焦点在开关仍可打开预览，Escape 关闭并把焦点送回开关。
- 仅宽窗口 + 已收起 + 非沉浸阅读时触发；compact / 已展开 / 沉浸不触发；不改变内容区布局、不写 `bookshelfExpanded`。
- 竖向模式下预览内容为固定入口 + 竖向标签列表（复用 `widget.navigation`）。

## 删掉的菜单

- `workspace_tab_strip.dart`：标签右键菜单（`Move left` / `Move right`）及其枚举/弹单/上报链路全部删除；`_AllTabsButton` 的「All N」弹单与 `_menuAnchor` 保留。
- 相关测试断言改为「右键不出现菜单、不进入拖动状态」。
- README（中/英）同步去掉右键菜单描述。

## 测试计数

- 全量 `./tool/test.sh`：**5978 通过 / 150 跳过 / 0 失败**（改动前基线 5942 通过 / 150 跳过；净增 36 项）。日志：`tmp/vertical-logs/full-test.log`。
- 相关目录复跑（G2 卡）：`test/app_shell` + `test/features/favorites`：**852 通过 / 0 失败 / 0 skip**。
- settings + reader 相关复跑：**1159 通过 / 23 跳过 / 0 失败**。
- `fvm flutter analyze --fatal-infos --fatal-warnings`：**0 项**；改动 Dart 文件 `dart format --set-exit-if-changed` 通过（24 个文件）。
- `check_architecture_dependencies.py` / `check_structure_imports.py` / `release_version.py --check`：全部干净；`git diff --check` 干净；`pubspec.lock` 零差异；`openspec validate vertical-tab-sidebar --strict` 与 `--specs --strict`（48 项）通过。

## 局限

- tasks.md §9（owner 实机验收）未做：Linux niri / macOS 上竖向列表拖动换位、左边缘热区手感与延迟、macOS 顶部（traffic-lights）与窄窗覆盖层等需要 owner 按 9.1–9.4 实际确认。
- 未改 `WorkspaceRecord` 磁盘格式；没有做旧快照迁移（本 change 不引入新的常驻标签，旧快照天然兼容）。
- 竖向列表宽度沿用侧栏宽度，未提供宽度拖拽；固定入口按钮永远新建（不防止连点重复开同类型标签，这是 owner 决定的语义）。
- 未做竖向列表的键盘拖动重排（沿用横向现有的拖动语义）。

## 2026-12-18 验收打回修复（§10）

提交链：`adf38ca`（spec/tasks/design 增量）→ `a7fed8a`（§10.3 拖拽保持预览）→ `7e86b12`（§10.4 阅读器手势守卫）→ `8b8930b`（§10.1 侧边模式平台顶栏适配）→ `9b771fd`（§10.2 macOS 红绿灯显隐）→ 本提交（§10.5 回归与交付）。

### 修复内容

- **侧边标签模式的平台顶栏适配（§10.1）**：标签栏位置为「侧边」时，macOS 与 Linux 隐藏独立可见顶栏（内容从窗口顶部开始）；侧边栏顶部承载后退、前进、侧边栏开关与拖窗区，侧栏展开或悬停预览可见时显示，折叠且无预览时隐藏；Windows 保留现有顶栏；顶部标签栏模式不变。新增 `lib/components/desktop_top_bar.dart` 中的侧栏头部控件、`test/app_shell/workspace_side_platform_header_test.dart`。
- **macOS 红绿灯随侧栏显隐（§10.2）**：新增 `lib/components/desktop_traffic_lights.dart`（`MethodChannel('venera/method_channel')` 的 `setTrafficLightsVisible(bool)`，macOS 上由侧栏可见状态驱动，`_lastVisible` 去重、失败静默降级）；`macos/Runner/AppDelegate.swift` 加入该 case，对 `standardWindowButton(.closeButton/.miniaturizeButton/.zoomButton)?.isHidden` 设值；切回顶部标签栏时恢复可见。测试：`workspace_traffic_lights_test.dart`、`desktop_traffic_lights_test.dart`。
- **拖拽标签期间保持悬停预览（§10.3）**：`BookshelfWorkspace` 接入拖拽状态（`workspace_tab_drag` / `workspaceTabDragActive`），拖拽进行中不收起预览，拖拽结束后按指针位置恢复宽限期规则；`test/app_shell/bookshelf_hover_preview_test.dart` 增补 3 条用例。
- **阅读器路由不参与导航手势跟踪（§10.4）**：`TrackpadSwipeDetector._start` 结合 `isReaderRoute()` 不进入跟踪，`_update` 防御手势中切到阅读器的情况；阅读页内不再显示前进/后退指示器/动画；`test/foundation/trackpad_swipe_test.dart` 增补回归。

### 门禁（修复后）

- 全量 `./tool/test.sh`：**5996 通过 / 150 跳过 / 0 失败**（修复前 5978 / 150 / 0；净增 18）。
- `fvm flutter analyze --fatal-infos --fatal-warnings`：0 项；改动 Dart 文件 `dart format --set-exit-if-changed` 通过（16 个文件）。
- `check_architecture_dependencies.py` / `check_structure_imports.py` / `release_version.py --check`：clean；`git diff --check` 干净；`pubspec.lock` 零差异；`openspec validate vertical-tab-sidebar --strict` 与 `--specs --strict`（48 项）通过。

### 局限（修复后仍待 owner）

- macOS 真机尚未验证红绿灯显隐、侧栏顶部占位对齐、隐藏顶栏后的窗口拖动（Linux 无 Xcode/swiftc，Swift 只做了人工语法复核）。
- niri 上侧边模式去顶栏后的实际观感/拖窗由 owner 按 10.6 复验；`tasks.md` 的 §9（9.1–9.4）与 §10.6 仍待勾选。

## 2026-12-18 验收打回修复第二轮（§11）

提交链：`4da1218`（spec/tasks/design 增量）→ `404de52`（§11.1–11.2 热区加宽 + 预览点击不收起）→ `8ba97e5`（§11.3 新建置顶 + 左下角设置）→ 本提交（§11.4 回归与交付）。

### 修复内容

- **边缘热区加宽（§11.1）**：`AppSizes.sidebarEdgeHotZoneWidth` 8 → 16 逻辑像素（`lib/design_system/tokens.dart:72`）；仍只 hover 监听不拦截内容交互，进入延迟与宽限期不变。
- **指针在侧边栏内不自动收起（§11.2）**：删除 `BookshelfPreviewActivationDismiss` 的「点击即隐藏预览」路径（`lib/components/bookshelf_preview.dart` 中移除该组件及其使用）；预览收起只由指针移出面板经宽限期、Escape、或显示条件失效触发。新建标签、关闭当前标签、切换标签、点击导航/搜索/设置后，只要指针仍在面板内预览保持显示；测试：`bookshelf_hover_preview_test.dart` 与 `workspace_vertical_tabs_test.dart` 增补回归。
- **竖向列表：顶部新建 + 左下角设置（§11.3）**：`VerticalTabList` 顶部第一项为「新建标签」按钮（始终可见），其后是固定入口行、普通标签列表，底部左下角为设置按钮；`DesktopWorkspace` 传入 `onOpenSettings`（既有 `_showSettings` 语义：往当前标签栈推 settings）；补/更新 `vertical_tab_list_test.dart`、`workspace_vertical_tabs_test.dart`。

### 门禁（第二轮修复后）

- 全量 `./tool/test.sh`：**6000 通过 / 150 跳过 / 0 失败**（上一轮 5996 / 150 / 0；净增 4）。
- `fvm flutter analyze --fatal-infos --fatal-warnings`：0 项；改动 Dart 文件 `dart format --set-exit-if-changed` 通过。
- `check_architecture_dependencies.py` / `check_structure_imports.py` / `release_version.py --check`：clean；`git diff --check` 干净；`pubspec.lock` 零差异；`openspec validate vertical-tab-sidebar --strict` 通过。

### 局限（第二轮修复后仍待 owner）

- tasks.md §9（9.1–9.4）、§10.6、§11.5 仍待 owner 实机复验（macOS 真机红绿灯与顶栏隐藏、niri 侧边模式观感、拖拽与双指手势手感）。

## 2026-12-18 验收打回修复第三轮（§12）

提交链：`406cfe3`（spec/tasks/design §12）→ `a78cf75`（§12.1–12.2 拖拽放下时序，P 卡）→ `8b6648b`（§12.4 spec）→ `dcbc223`（§12.4 Linux 缩放边，Q 卡 + Alma Dart 补充）→ 本提交（§12.3 回归与交付）。

### 修复内容

- **竖向拖拽放下先重排再收起预览（§12.1–12.2，`a78cf75`）**：根因是 Flutter 3.47.7 `SliverReorderableList._DragInfo` 放下后要等 250ms 返场动画才经 `_dropCompleted` 调 `onReorder`，而 `vertical_tab_list.dart` 在指针 up 时就把 `workspaceTabDragActive` 置 false → `BookshelfWorkspace` 160ms 后隐藏并卸载预览 → `onReorder` 丢失（侧栏收起且顺序没变）。修法：`VerticalTabList` 改为 Stateful，拖拽 hold 直到 `onReorder` 在 try/finally 里执行完毕才释放（无位移点击/取消用 300ms 兜底，晚于放下动画）；新增 `workspaceTabDragReleasePosition`，放下位置与预览面板 `GlobalKey` 矩形比对——在面板内则保持预览，并通过 `GestureBinding` 全局 pointer 路由跟踪后续 hover/move 重新评估（移出后按宽限期收起），面板外按既有规则收起；横向标签行不受影响。新增 3 条真实拖放用例（B 拖到 A 上方换位且预览保持、拖出面板后收起、按下不移不松手不卡住）。
- **Linux 去窗口边缘缩放（§12.4，`dcbc223` + Q 卡）**：`linux/my_application.cc` 不再创建/挂载 `GtkHeaderBar`（不调 `gtk_window_set_titlebar`），仅 `gtk_window_set_title` + `gtk_window_set_decorated(FALSE)`，消除 GTK CSD 隐形缩放边距（niri 视为 window-initiated resize）；`lib/components/window_frame.dart` 的 Linux `VirtualWindowFrame` 去掉 `DragToResizeArea`（8px 边缘 `windowManager.startResizing`），不再显示缩放光标、不再吞左缘 8px 热区；保留虚拟边框/圆角/内边距，清理未用 `_isFullScreen`。niri-stage 实测：改前右缘 x=764 拖拽 762→898；改后左右缘（含 x=5）拖拽 `window_size` 保持 [762,952]，x=12 命中悬停预览；Linux debug 构建成功。`design-system/desktop-shell` 新增「Linux 窗口不携带客户端装饰缩放边」。

### 门禁（第三轮修复后）

- 全量 `./tool/test.sh`：**6003 通过 / 150 跳过 / 0 失败**（上一轮 6000/150/0；净增 3）。
- `fvm flutter analyze --fatal-infos --fatal-warnings`：0 项；改动 Dart 文件 `dart format --set-exit-if-changed` 通过。
- `check_architecture_dependencies.py` / `check_structure_imports.py` / `release_version.py --check`：clean；`git diff --check` 干净；`pubspec.lock` 零差异；`openspec validate vertical-tab-sidebar --strict` 通过。

### 局限（第三轮修复后仍待 owner）

- tasks.md §9、§10.6、§11.5、§12.5 待 owner 实机复验（macOS 红绿灯/去顶栏/拖动；niri 侧边模式观感、拖边不再缩放与左缘 16px 热区、竖向拖拽 B→A 换位后侧栏保持、阅读页双指翻页无导航动画）。
- niri-stage 无法验证 `Mod`+右键交互缩放（stage 无 binds），但 niri 自身该路径不依赖 CSD margin 或 `DragToResizeArea`。
- `VirtualWindowFrame` 的圆角/阴影/内边距在 Linux 保留；若 owner 认为 niri 下也是多余装饰，可后续单独裁决。
