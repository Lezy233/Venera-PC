# Tasks

> 环境：`./tool/test.sh` 跑全量测试（已含 `LD_LIBRARY_PATH`）；`fvm flutter analyze --fatal-infos --fatal-warnings`。代理 `127.0.0.1:9527`。
> 前置：无。本 change 建立在 `workspace/tabs`、`workspace/tab-reorder`、`shell/bookshelf-hover-preview`、`favorites/sidebar-sections` 现有实现之上。

## 1. 现状核查

- [x] 1.1 核对 `WorkspaceTabStrip`（`lib/app_shell/workspace/workspace_tab_strip.dart`）的入参、右键菜单（`onSecondaryTap`/`_showMenu`/`Move left`/`Move right`）、空白区双击与窗口拖动区、漫画 `DragTarget`，列出竖向列表需要复用的回调集合。验收点：清单带行号。
- [x] 1.2 核对 `DesktopWorkspaceState._buildWorkspaceTabs`、`DesktopChrome.setWorkspaceTabs` 与 `DesktopTopBar` 的布局关系：顶栏去掉标签后剩余哪些控件（后退/前进、搜索框、窗口控制、拖窗空白区）。验收点：写出顶栏改动点。
- [x] 1.3 核对侧栏渲染：`NaviPane.buildBookshelfNavigation()`（`lib/components/navigation_bar.dart`）、`BookshelfWorkspace` 的 expanded/compact/immersive 分支、`_navigateRoot`/`_showSearch`，确认五个固定入口对应的 `WorkspacePageKind`（search/home/favorites/explore/categories）。验收点：五个 kind 与现有入口一一对应。
- [x] 1.4 核对收藏标签页里的窄窗分组选择器：组件位置、是否可直接在 `FavoritesPage` 复用、与侧栏收藏树共享的状态来源。验收点：给出复用的组件位置或需要的抽取点。
- [x] 1.5 核对现有悬停预览触发链：`DesktopBookshelfToggle` 的 `MouseRegion`/`Focus` → `bookshelfPreviewPointer`/`bookshelfPreviewFocus` → `BookshelfWorkspace._previewVisible`，以及相关测试（`test/app_shell/bookshelf_*`、`desktop_top_bar_test.dart`、`sidebar_presentation_test.dart`）。验收点：列出需改断言与可保留用例。

## 2. 位置偏好与工作区模型

- [x] 2.1 在设置「工作区」分区（`lib/features/settings/app.dart` 的 `Workspace` 分区）新增「标签栏位置」选项：顶部（默认）/ 侧边；新增键 `workspaceTabBarPosition`（`top` / `side`，缺失/非法回退 `top`），沿用既有设置读取/保存路径。验收点：读回旧数据默认是顶部。备注（2026-12-18）：`WorkspacePreferences.tabBarPosition` 使用既有 `ChoicePreference`（默认 `top`，值 `top`/`side`，缺失/非法回退 `top`）并登记 `all`；`app.dart` 工作区分区用 `SelectSetting.preference` 沿用既有 `appdata.updateSettings` 保存与反馈；`application_preferences_test.dart` 覆盖缺失/非法值回退与 `GlobalPreferenceStore` 读写。
- [x] 2.2 在 `DesktopWorkspaceState` 读取该偏好（监听设置变化，变更后无须重启即生效），提供切换后重渲染。验收点：`top` 时界面与现状完全一致。备注（2026-12-18）：`initState` 读取偏好并监听 `appdata.settings`，`dispose` 移除监听；`_onSettingsChanged` 检测偏好变化后走 `_scheduleSync` 重渲染；暴露 `tabBarPosition`/`hasSideTabBar`；`_syncChrome` 在 `top` 仍传 `_workspaceTabsBuilder`（与现状一致），`side` 传 `builder: null` 隐藏顶部标签行，保留后续侧栏竖向列表接入点。`workspace_settings_test.dart` 验证设置页 `Top`→`Side`→`Top` 即时生效且隐藏/恢复 `WorkspaceTabStrip`。
- [x] 2.3 确认 `WorkspaceRecord` 无需改磁盘版本；切换位置不改变 `tabs`/`activeId`/各标签路由栈与运行实例。验收点：切换前后 `tabs` 顺序与现场一致。备注（2026-12-18）：`lib/foundation/workspace_record.dart` 零改动，磁盘版本仍为 1；切换只改顶栏渲染，不触碰 `record`/`_tabs`；`workspace_settings_test.dart` 在每次选择后断言 tabs 数量、activeId、路由栈，并在偏好即时切换前后断言收藏页 state、滚动偏移与多选现场不变，`workspace_record_test.dart` 既有版本/往返用例通过。
- [x] 2.4 新文案（`Tab bar position`、`Top`、`Side`，及实现需要的提示词）走 `.tl` 并补 `assets/translation.json` 的 zh_CN/zh_TW。验收点：两语言 key 完整。备注（2026-12-18）：`assets/translation.json` zh_CN（`标签栏位置`/`顶部`/`侧边`）与 zh_TW（`標籤欄位置`/`頂部`/`側邊`）均已补齐，`translations_test.dart` 字面量 key 完整性通过。

## 3. 竖向标签列表组件

- [x] 3.1 新增 `lib/app_shell/workspace/vertical_tab_list.dart`：顶部固定入口区（搜索、主页、收藏、发现、分类五个按钮，图标 + 提示，可键盘聚焦），点击调用 `openBackground(root(kind), activateNow: true)` 永远新建标签；固定入口不进入 `WorkspaceRecord.tabs`、无关闭按钮、不可拖动。验收点：点两次「收藏」得到两个独立标签。备注（2026-12-18）：已新增 `VerticalTabList`，固定入口按 `search/home/favorites/explore/categories` 顺序渲染五个可聚焦 `IconButton`（图标 + 现有 `.tl` 文案 tooltip：`Search`/`Home`/`Favorites`/`Explore`/`Categories`），每次点击构造新的 `WorkspaceRouteRecord(kind: kind)` 调 `openBackground(..., activateNow: true)`；固定入口位于 `ReorderableListView` 之外，无关闭按钮、不写入 tabs、不可拖。`test/app_shell/vertical_tab_list_test.dart` 覆盖顺序、tooltip、无关闭按钮、连点两次收藏生成两个独立标签。
- [x] 3.2 固定入口下方为竖向普通标签列表（`ReorderableListView.builder`），每项显示标题（复用 `workspaceTitle`）、激活态、关闭按钮；点击激活、关闭走既有策略；上下拖动换位沿用 `newIndex > oldIndex ? newIndex - 1 : newIndex` 换算并调用同一 `reorderTab`。验收点：重排后激活标签与各标签现场不变。备注（2026-12-18）：竖向 `ReorderableListView.builder`（`buildDefaultDragHandles: false` + `ReorderableDragStartListener`）以 `ValueKey(tab.id)` 为项键；标题复用 `workspaceTitle(tab.current)`，激活态以 `Semantics(selected)` 与 accent 容器色呈现，关闭按钮始终可见；`onReorder` 沿用既有换算并交 `reorder` 回调；拖动期间同步维护 `workspaceTabDragActive` 以抑制触控板滑动。测试覆盖上下重排、`reorderTab` 索引、激活标签不变。
- [x] 3.3 列表底部提供始终可见的「新建标签」按钮（`newTab`）；列表下方空白区双击新建并激活标签（双击标签本体只激活）；把漫画拖到列表/标签上仍 `openBackground` 后台打开。验收点：三条交互均有实现。备注（2026-12-18）：底部固定 `Tooltip('New tab') + TextButton.icon(Icons.add)` 调 `newTab`；`Expanded` 内 Stack 底层 `GestureDetector(onDoubleTap: newTab)` 承接列表下方空白区，标签本体位于上层仅触发 `activate`；外层 `DragTarget<WorkspaceComicDrag>` 忽略 cancelled 并逐 route 调 `openBackground(route)`（默认后台不激活）。测试覆盖按钮、空白双击、标签双击不新建、漫画拖入。
- [x] 3.4 竖向列表不做右键菜单；不使用 `WorkspaceWindowDragArea`（无窗口拖动冲突）；宽度沿用侧栏宽度 `AppSizes.bookshelfWidth`，文本溢出按现有侧栏规则截断。验收点：widget 测试无溢出报错。备注（2026-12-18）：未引入右键/弹单或 `WorkspaceWindowDragArea`；根节点 `SizedBox(width: AppSizes.bookshelfWidth)`，标题 `maxLines: 1, overflow: TextOverflow.ellipsis` 并带 Tooltip；测试断言宽度 224、右键无 `PopupMenuItem`、树中无 `WorkspaceWindowDragArea`、长标题无溢出异常。
- [x] 3.5 新文件登记到 `doc/architecture/dependency_baseline.json`（`ui_files` 或 `business_files` 按实际）；如涉及 watched 表同步 `check_architecture_dependencies.py`。验收点：`python3 .github/scripts/check_architecture_dependencies.py` 干净。备注（2026-12-18）：`vertical_tab_list.dart` 归类 UI 文件，已加入 `doc/architecture/dependency_baseline.json` 的 `ui_files`；未使用 `appdata` 设置键，不涉及 `check_architecture_dependencies.py` watched 表；`check_architecture_dependencies.py` 输出 `Architecture dependency baseline is clean.`，`check_structure_imports.py` 输出 clean。

## 4. 侧栏整合（竖向模式）

- [x] 4.1 `NaviPane`/`BookshelfWorkspace` 在竖向模式下把侧栏顶部内容替换为「固定入口 + 竖向标签列表」，不再渲染收藏树；横向模式保持现状（搜索 + 四项 + 收藏树）。验收点：两种模式各自内容正确。备注（2026-12-18）：`NaviPane` 新增可选 `sideNavigation` 槽，`DesktopWorkspaceState.build` 在 `hasSideTabBar` 时传入接入 `record`/`activateTab`/`close`/`newTab`/`reorderTab`/`openBackground` 的 `VerticalTabList`；`buildBookshelfNavigation()` 在 `sideNavigation != null` 时优先返回它，不再渲染 Search+四项+设置入口，顶部模式仍走原有分支。`workspace_vertical_sidebar_test.dart` 断言顶部/侧边模式侧栏内容互换。
- [x] 4.2 收藏标签页在竖向模式下显示既有窄窗分组导航选择器（本地/系列/网络，折叠状态与键盘行为沿用 `favorites/sidebar-sections`）；横向模式不重复显示。验收点：竖向模式下收藏页可选择分组与返回。备注（2026-12-18）：`FavoritesPage` 监听 `workspaceTabBarPosition`，侧边模式隐藏常驻桌面收藏树并在页面左侧内嵌复用 `FavoritesFolderSidebar(withAppbar: true)` 分组选择器（共享 `_sections`/`_sectionFeedback`/当前项/键盘行为，`FavoritesFolderSidebar` 新增可选 `onClose`）；选择条目或 CloseButton 关闭选择器返回内容，Local/Network 与空状态通过 Folders 入口重新打开（`forceShowFolders` 透传）；切回顶部恢复桌面收藏树。`workspace_vertical_sidebar_test.dart` 覆盖三组、折叠、选择返回与切回顶部。
- [x] 4.3 窄窗（compact）覆盖层侧栏在竖向模式下同样显示固定入口 + 标签列表；沉浸阅读按既有规则隐藏侧栏与竖向标签列表。验收点：两种形态各一条用例。备注（2026-12-18）：`BookshelfWorkspace` 的 expanded/compact 覆盖层与预览共用 `widget.navigation`（侧边模式即 `VerticalTabList`），沉浸条件沿用既有 `!immersive` 门控同时隐藏侧栏与预览；`workspace_vertical_sidebar_test.dart` 覆盖 600 宽 compact 覆盖层固定入口/标签列表与 immersive 隐藏恢复。
- [x] 4.4 竖向模式顶栏去掉横向标签行后，剩余空白区仍由 `WorkspaceWindowDragArea` 承接窗口拖动与双击新建；搜索框/后退/前进/窗口控制位置不变。验收点：与 `workspace/tab-drag` 现有契约一致。备注（2026-12-18）：`DesktopWorkspaceState._syncChrome` 在侧边模式向 `setWorkspaceTabs` 传入 `_sideTitleBarBuilder`，顶栏空白区渲染 `WorkspaceWindowDragArea(onDoubleTap: newTab)`；开关/后退/前进等既有控件位置不变，横向模式仍渲染 `WorkspaceTabStrip`。`workspace_vertical_sidebar_test.dart` 断言控位置不变、空白双击新建标签及空白拖动调用 `startDragging`。

## 5. 边缘热区悬停预览

- [x] 5.1 在 `AppSizes` 新增 `sidebarEdgeHotZoneWidth`（初值 8 逻辑像素），在 `BookshelfWorkspace` 左侧加不拦截点击的悬停热区（`MouseRegion`），指针进入热区触发既有预览显示（延迟沿用现有 `AppMotion` 值，≤300ms）；指针离开面板仍走既有宽限期关闭。验收点：热区不遮挡内容区点击/滚动。备注（2026-12-18）：`AppSizes.sidebarEdgeHotZoneWidth = 8`；`BookshelfWorkspace` 的 `Stack` 顶层新增 `ValueKey('bookshelf-edge-hot-zone')` `Positioned` + `MouseRegion(hitTestBehavior: HitTestBehavior.translucent)`，仅 hover 监听、进入后在 `_previewEligible` 时写 `bookshelfPreviewPointer`，延迟/宽限期沿用 `AppMotion.fast` 160ms；`bookshelf_hover_preview_test.dart` 验证延迟显示、移开宽限期关闭、面板内保持，以及左边缘点击与滚动正常落到内容区。
- [x] 5.2 `DesktopBookshelfToggle` 的 `MouseRegion` 悬停不再写 `bookshelfPreviewPointer`（不再由开关悬停触发预览）；点击开关仍切换固定展开/收起；键盘焦点在开关仍可显示预览（无障碍等价保留，Escape 关、焦点回开关）。验收点：悬停开关不出现预览、聚焦开关出现预览。备注（2026-12-18）：移除 `DesktopBookshelfToggle` 与其本地工具栏开关的 pointer hover claim，保留点击切换与焦点 claim/`registerBookshelfPreviewTriggerFocus`；测试覆盖悬停开关不触发预览、点击仍写 `bookshelfExpanded`、顶栏开关聚焦立即显示预览、Escape 关闭且焦点回开关。
- [x] 5.3 互斥保持不变：仅宽窗口 + 已收起 + 非沉浸时触发；compact、已展开、沉浸阅读不触发；预览不改变内容区布局、不写 `bookshelfExpanded`。验收点：四条用例。备注（2026-12-18）：`_previewEligible`（宽窗非 compact + 已收起 + 非沉浸）同时约束热区 claim 与预览渲染；切换形态时释放热区 claim 并重置状态；compact/expanded/immersive 三条边缘热区不触发用例 + 内容区 `left` 不变/不写偏好用例均通过。
- [x] 5.4 竖向模式下预览内为固定入口 + 竖向标签列表；点击固定入口（如搜索）后打中新标签并关闭预览。验收点：一次点击生效。备注（2026-12-18）：预览继续复用 `widget.navigation`，因此 F 卡把侧栏内容切到固定入口 + `VerticalTabList` 后预览自动同源；`BookshelfPreviewActivationDismiss` 在点击完成时关闭预览且入口自身回调先执行；本卡以横向 Search 预览点击（`searchCalls == 1` 且预览关闭）保证一次点击链路，竖向内容由 F 卡接入验收。

## 6. 删除标签栏右键菜单

- [x] 6.1 删除 `workspace_tab_strip.dart` 中标签右键菜单相关代码（`onSecondaryTap` 上报、`_showMenu`、`Move left`/`Move right` 文案与样式），删除或调整对应测试。验收点：右键标签不出现菜单、不进入拖动状态。备注（2026-12-18）：已删 `_Tab.onSecondaryTap` 入参与字段、`_TabState.onSecondaryTapUp`（连带只剩空壳的外层 `GestureDetector`）、`_TabMenuAction` 枚举与顶层 `_showTabMenu`；`_menuAnchor` 与 `_AllTabsButton._showMenu`（All N 弹单）保留。测试改为断言无菜单：`workspace_tab_strip_test.dart` 两个用例（首/末标签右键均无 `PopupMenuItem`、无 `Move left/right`、顺序与激活不变、不进入拖动状态），`workspace_tab_reorder_lifecycle_test.dart` 新增 `expectNoTabMenu` + 改用真实拖动 `dragTab` 作为唯一重排入口。
- [x] 6.2 清理 `assets/translation.json` 中不再被引用的相关词条（先确认无其它引用）。验收点：`grep` 无残留引用。备注（2026-12-18）：`grep` 确认 `Move left` / `Move right` 仍被 `lib/foundation/shortcuts/shortcut_registry.dart` 的 `reader.moveLeft` / `reader.moveRight` 动作标题引用（`lib/features/settings/keyboard_shortcuts.dart` 经 `action.titleKey.tl` 展示），删除会破坏快捷键页中文显示，故 zh_CN（`:49-50`）与 zh_TW（`:1196-1197`）词条保留；标签栏右键菜单侧引用已清零（`grep` 无 `_showTabMenu` / `_TabMenuAction` / `onSecondaryTap`）。

## 7. 测试

- [x] 7.1 新增 `test/app_shell/workspace_vertical_tabs_test.dart`：位置偏好默认/持久化/即时切换；五个固定入口顺序与「永远新建」；固定入口无关闭与拖动；竖向列表上下重排与激活保持；新建按钮与空白双击；漫画拖入；沉浸/窄窗。验收点：用例逐条对应 `workspace/vertical-tabs` 场景。备注（2026-12-18）：新增 18 个用例，全部挂载生产壳（`MainPage` → `DesktopWorkspace` → `BookshelfWorkspace`）。覆盖：位置偏好缺失/非法值（含非字符串）回退顶部、顶部↔侧边即时切换保留 tabs/顺序/activeId/路由栈/页面 State 与零重载（`source.requests` 不变）、经 `appdata.updateSettings` 落盘后重载并重挂载仍是侧边；五个固定入口顺序（渲染顺序 + tooltip + 无关闭按钮）与「永远新建」（点两次收藏得到两个独立标签、各自独立路由栈；search/favorites/explore/categories 各自建对应根页并激活）、固定入口拖动不重排且清空全部普通标签后仍在、键盘聚焦 + Enter 激活；竖向上下拖动换位保持激活标签并写入 `workspaceSnapshot`、长列表滚到底新建按钮仍可见可点、空白双击新建且标签双击只激活、漫画拖入后台建标签不重排、右键无菜单不进拖动态；侧栏不渲染收藏树、收藏页内分组选择器（三组/折叠记忆/选择返回/切回顶部恢复树）、沉浸隐藏与恢复、600 宽 compact 覆盖层显示固定入口与竖向列表。局限：Home 根页需应用级 scope（data sync / follow updates），本宿主不挂载，故其点击由 `vertical_tab_list_test.dart` 覆盖。`./tool/test.sh` 本文件 18 通过 0 skip；`fvm flutter analyze --no-pub --fatal-infos --fatal-warnings` 0 项；`dart format` 无改动。
- [x] 7.2 新增边缘热区用例（可并到 `bookshelf_*` 测试）：进入边缘热区延迟后显示预览；悬停开关不触发；移开经宽限期关闭；不写偏好、不位移内容；immersive/compact/expanded 不触发。验收点：逐条对应 `shell/bookshelf-hover-preview` 场景。备注（2026-12-18）：`bookshelf_hover_preview_test.dart` 新增 2 例——「进入左边缘 300ms 内显示预览且重读偏好仍为收起」（场景「指针进入左边缘出现预览」+ 300ms 上界）、「预览显示时点击开关 → 固定展开并写偏好、浮层消失、已展开后热区不再出预览」（场景「点击开关仍然固定展开」）；修改 2 例——compact 用例补「点击开关仍打开覆盖层遮罩且无预览」、immersive 用例补「开关键盘聚焦也不出预览」。§5 已落并复核保留：延迟显示/内容不位移、悬停开关不触发且零写盘、宽限期关闭（两条）、从边缘移入面板不闪烁、热区不拦截点击与滚动、expanded 不触发。另在 `workspace_vertical_sidebar_test.dart` 新增 1 例：竖向模式左边缘热区预览内为固定入口 + `VerticalTabList`、内容不位移、不写偏好、不出现收藏树（design D5「横向与竖向都生效」）。本卡相关 4 文件 `./tool/test.sh` 51 通过 0 skip；analyze 0 项；`dart format` 无改动。
- [x] 7.3 修改既有断言：`test/app_shell/workspace_tab_reorder_lifecycle_test.dart`、`workspace_keyboard_test.dart` 等中关于右键菜单「Move left/Right」的用例改为断言无菜单；`desktop_top_bar_test.dart` 中开关悬停触发预览的用例改为不触发；补齐收藏竖向导航用例。验收点：列出改动用例清单。备注（2026-12-18）：① 右键菜单：§6.1 已把 `workspace_tab_strip_test.dart` 两例与 `workspace_tab_reorder_lifecycle_test.dart`（`expectNoTabMenu` + 真实拖动唯一入口）改为断言无菜单，本卡复核全仓 `Move left`/`Move right` 仅剩 `findsNothing` 断言与 reader 快捷键动作 `reader.moveLeft/Right`（与标签菜单无关），`workspace_keyboard_test.dart` 无标签菜单断言、无需改动。② `desktop_top_bar_test.dart` 原无开关悬停预览用例（recon §1.5），新增 1 例：悬停 `DesktopBookshelfToggle` 不再写 `bookshelfPreviewPointer`、键盘聚焦仍写 `bookshelfPreviewFocus`、点击仍切换。③ 收藏竖向导航：`sidebar_sections_test.dart` 新增 2 例——「竖向选择器当前项标记 + 键盘 Enter/方向键折叠展开」「选择器折叠状态与切回顶部的侧栏树共享并跨重启保持」；既有 `workspace_vertical_sidebar_test.dart`、`workspace_vertical_tabs_test.dart` 的选择器与切回顶部恢复树用例保留。改动用例清单写入提交说明。
- [x] 7.4 回归：`./tool/test.sh` 全量通过、0 新增 skip；受影响的 workspace、bookshelf、favorites、settings、reader 相关文件单独再跑一次。验收点：计数写入交付说明。

## 8. 自检与交付

- [x] 8.1 `fvm flutter analyze --fatal-infos --fatal-warnings` 0 项；`fvm dart format --output=none --set-exit-if-changed` 对改动 Dart 文件通过。验收点：两项命令结果。
- [x] 8.2 `python3 .github/scripts/check_architecture_dependencies.py`、`check_structure_imports.py`、`.github/scripts/release_version.py --check` 干净；`openspec validate vertical-tab-sidebar --strict` 通过。验收点：三项输出。
- [x] 8.3 `git diff --check` 干净；`pubspec.lock` 零差异；`WorkspaceRecord` 磁盘格式无变化。验收点：确认。
- [x] 8.4 编写 `delivery.md`：改动文件、位置偏好键与默认值、固定入口与竖向列表行为、边缘热区参数、删掉的菜单、测试计数与局限。验收点：含以上各节。

## 9. 真实入口验收（待 owner）

- [ ] 9.1 侧栏收起 → 指针移到窗口左边缘 → 预览展开（横向与竖向各一次）；内容区不位移；离开后收起；悬停顶栏开关不再出预览。验收点：与 spec 逐条一致。
- [ ] 9.2 切到侧边标签栏：五个固定入口顺序正确；点「收藏」新建收藏标签；连点两次得到两个独立收藏标签；固定入口不能拖动/关闭。验收点：实际操作记录。
- [ ] 9.3 竖向标签上下拖动换位（Linux niri 与 macOS 各一次）；激活标签与内容现场不变；空白双击/新建按钮可用；漫画拖入列表可用。验收点：操作记录。
- [ ] 9.4 右键标签无菜单；切回顶部位置后横向标签行、拖动、窗口拖动与原有行为不变；重启后位置偏好保持。验收点：确认。

## 10. 验收打回修复（2026-12-18）

- [ ] 10.1 侧边标签模式的平台顶栏适配：macOS 与 Linux 在标签栏位置=侧边时不再渲染独立可见顶栏（内容从窗口顶部开始）；侧边栏顶部承载后退、前进、侧边栏开关，侧栏折叠且无悬停预览时一并隐藏；Windows 保持现有顶栏；顶部标签栏模式不变。验收点：按平台分支的 widget 测试（`debugDefaultTargetPlatformOverride`）。
- [ ] 10.2 macOS 红绿灯随侧栏显隐：侧边模式下侧边栏顶部为原生红绿灯预留占位与拖窗区；通过原生 MethodChannel + Swift 在侧栏隐藏时隐藏标准窗口按钮，展开或悬停预览出现时恢复显示；切回顶部标签栏恢复；侧栏顶部保留拖窗区。验收点：Swift 与 Dart 调用覆盖单元测试；macOS 真机验证列 10.6。
- [x] 10.3 拖拽标签期间保持悬停预览：把 `workspaceTabDragActive` 接入预览隐藏判定（拖拽进行中禁止收起；拖拽结束后按指针位置恢复宽限期规则）；补回归测试。备注（2026-12-18）：`workspaceTabDragActive` 定义迁至 `foundation/workspace_tab_drag.dart`（`workspace_tab_strip.dart` 继续导出同名全局 notifier，已登记 `dependency_baseline.json` 的 `ui_files`）以避开 `components -> app_shell` 受限导入；`BookshelfWorkspace` 在 `initState`/`dispose` 订阅/退订，拖拽中取消隐藏计时器且 `_schedulePreviewHide` 与计时器回调均跳过，拖拽结束为 false 后按 `_syncPreviewFromTriggers` 重走指针/触发区宽限期规则；`bookshelf_hover_preview_test.dart` 新增 3 例：拖拽中移出面板不收起且松手在外按宽限期收起、松手仍在面板内保持、dispose 后 notifier 变更无异常。
- [x] 10.4 阅读器路由不参与导航手势跟踪：`TrackpadSwipeDetector._start`（及更新）在 `isReaderRoute()` 为真时不跟踪、不显示指示器/动画；补阅读页 pan-zoom 无导航指示器且不打断翻页的回归测试。备注（2026-12-18）：`_start` 改为 `enabled() && !isReaderRoute()`；`_update` 在 `isReaderRoute()` 时取消跟踪并立即 `_hideIndicator()`；`_evaluate` 保留 `isReaderRoute()` 兜底。`trackpad_swipe_test.dart` 新增 3 例：阅读路由双向滑动全程无指示器且不触发 onBack/onForward、手势中切到阅读路由取消并隐藏、阅读路由事件仍下传给子 Listener（不吞事件）；原非阅读页用例全部保留通过。`continuous_input_test.dart` 复核双指 pan-zoom 滚动/fling 未被干扰。本文件 18 通过 0 skip、continuous_input 4 通过 0 skip；analyze 0 项；format 无改动。
- [ ] 10.5 回归与门禁：受影响测试全绿、全量 `./tool/test.sh` 0 失败、analyze 0、format、架构/结构/发布校验、openspec strict 通过；更新 delivery.md（修复说明与提交）。
- [ ] 10.6 owner 复验（macOS + niri）：按 9.1–9.4 与打回四条逐条复验。
