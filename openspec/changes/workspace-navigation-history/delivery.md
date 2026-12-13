# Delivery — workspace-navigation-history

> 交付范围：本文件只应答 tasks 4.3（五节交付说明）。
> 基线：分支 `dev`，HEAD `46c895e`（2026-12-14），工作区干净。
> 状态声明（照 tasks.md 实况，不越权勾选）：2.1–2.6、3.1–3.5、4.1–4.2 与 5.1/5.3 已勾；**2.7 的代码已随 `46c895e` 落地但 tasks 仍未勾**；**3.6（手势测试）无对应测试文件**；**5.2（macOS 触控板实机仲裁）未勾**。本文件不改 `lib/`、不改 `tasks.md`、不 commit。

## 1. 现状与事件证据

### 1.1 改动前现状（锚点 `7eab284^`，可逐条复核）

| # | 位置（改动前） | 事实 |
|---|----------------|------|
| 1 | `lib/components/desktop_chrome.dart:28–37` | `DesktopWorkspaceActions` 只有 `newTab / closeTab / nextTab / previousTab / back`，没有 `forward`；也没有可发布的 `canGoBack / canForward`（改动后新增于 `:105–106`、`:114–115`、`:274–285`）。 |
| 2 | `lib/components/window_frame.dart:442–443` | Back 只有一个永久可用的按钮：`tooltip: 'Back'.tl`、`onPressed: chrome.goBack`，没有置灰分支。 |
| 3 | `lib/app_shell/desktop_menus.dart:164` | `PlatformMenuItem(label: 'Back'.tl, onSelected: chrome.goBack)`，禁用态写法（`onSelected == null`）只用在既有的「Left sidebar」，导航组未使用。 |
| 4 | `lib/foundation/shortcuts/shortcut_registry.dart:107–109` | 全局动作只有 `workspace.back`，绑定 `SingleActivator(arrowLeft, alt: true)`；没有前进动作。 |
| 5 | `lib/app_shell/workspace/desktop_workspace.dart:360–367`（改动前） | `back()` 只是 `NavigationAdmission.allows(...) && canPop()` 后 `maybePop()`；Flutter `Navigator` 只提供 `pop`，**没有任何前进能力**，也没有历史模型。 |

补充事实：`lib/foundation/edge_back_gesture.dart:6` 的 `EdgeBackGestureDetector` 是单指针边缘手势，识别器在 `:76`（`_EdgeBackRecognizer extends OneSequenceGestureRecognizer`），与本 change 新增的触控板 pan-zoom 手势是两套独立机制。

### 1.2 触控板事件证据（macOS，2026-12-13，owner 提供，n=1 设备）

采集方式：临时全局 pointer 路由探针（探针片段见 `doc/acceptance-2026-12-13.md:99–105`），原始序列由 owner 回传，结论固化在 `design.md §9`（`:84–99`，随 `a0e34d6` 入库）。

| 动作 | 事件类型 | 典型数值（原始回传） |
|---|---|---|
| 双指左右滑 | `PointerPanZoomStart/Update/End` | `scale = 1.0` 恒定；`pan.x` 从 −2 累积到 **−89 / −117 / −149 / −178**；`pan.y` 绝对值 ≤ 3 |
| 双指上下滚 | `PointerPanZoom*`（**不是** `PointerScrollEvent`） | `pan.y` 从 −7 累积到 **−186**，反向一次到 **+365**；`pan.x` ≤ 37 |
| 双指捏合缩放 | `PointerPanZoom*` | `pan = (0,0)`；`scale` 1.01 → **1.72**（放大）、0.97 → **0.59**（缩小） |
| gallery 横向翻页 | `PointerPanZoom*` | `scale = 1.0`；`pan.x` 达 **+286 / +399**，也有 −198 / −181 |

由此得到三条可用/不可用的判据（`design.md §9.1`）：

1. macOS 触控板**不产生** `PointerScrollEvent`，滚动也是 pan-zoom → 原设计「手势期间横向 `ScrollNotification` 抑制」在 macOS 上是死条款，只能当其它平台兜底；
2. 80px 阈值**无法**区分导航滑动（−89 即达阈值）与 gallery 翻页（286–399，同样水平主导、同样 `scale=1.0`）；
3. 垂直判据（186/365 对 ≤ 37）与捏合判据（`pan` 恒 0、`scale` 明显偏离 1）可靠。

因此实施按 `design.md §9.2` 执行：新增「非阅读器路由」与「窗口左右边缘 24px 内起手」两个排他条件，并按 §9.2 的建议取**与**（最保守），不取或。

## 2. 改动文件

本 change 的六个代码/测试提交（`git show --numstat` 实测；文档提交单列）：

| 提交 | 文件 | 增/删 |
|---|---|---|
| `7eab284` feat(workspace): 前进历史栈与清空规则 | `lib/app_shell/workspace/desktop_workspace.dart` | +77 / −8 |
| `dd38ab0` feat(workspace): 发布前进/后退可用性 | `lib/app_shell/workspace/desktop_workspace.dart` | +18 / −0 |
| | `lib/components/desktop_chrome.dart` | +19 / −1 |
| `5243220` feat(shortcuts): 注册 workspace.forward（Alt+Right） | `lib/app_shell/global_shortcuts.dart` | +2 / −0 |
| | `lib/foundation/shortcuts/shortcut_registry.dart` | +6 / −0 |
| | `test/foundation/shortcuts/shortcut_registry_test.dart` | +7 / −2 |
| `79fd02d` feat(workspace): 前进按钮与导航菜单项 | `assets/translation.json`（zh_CN `前进` `:147`，zh_TW `前進` `:1284`） | +2 / −0 |
| | `lib/app_shell/desktop_menus.dart` | +12 / −1 |
| | `lib/components/bookshelf_workspace.dart` | +27 / −3 |
| | `lib/components/window_frame.dart` | +26 / −3 |
| `3fc7872` test(workspace): 前进历史语义与导航 UI 用例 | `test/app_shell/workspace_forward_history_test.dart`（新） | +343 / −0 |
| | `test/app_shell/workspace_navigation_ui_test.dart`（新） | +364 / −0 |
| `46c895e` feat(workspace): 触控板双指滑动前进/后退 | `lib/foundation/trackpad_swipe.dart`（新） | +132 / −0 |
| | `lib/app_shell/workspace/desktop_workspace.dart` | +107 / −73（`-w` 忽略缩进后只有 +35 / −1，其余为包裹 `TrackpadSwipeDetector` 的整段重排） |

文档类提交：`a0e34d6`（`design.md` +30、`tasks.md` 1 行，§9 实测与仲裁修订）、`adf59b9`（`tasks.md` 34 行，按 owner 验收结果勾选）。

改动后关键位置（当前 HEAD，供复核）：

- 前进栈与标记：`desktop_workspace.dart:666–673`（`forward` / `pendingBack` / `pushingForward`，注释明确「never written to `WorkspaceTabRecord`」）。
- `back()` 只在本次 pop 成功时播种前进栈：`:404–426`（含 `addPostFrameCallback` 兜底清标记）。
- `forward()`：`:427–445`（`push` 成功后才 `removeLast()`）。
- 可用性发布：`:239–247`（只从当前标签重算）→ `desktop_chrome.dart:274–285`。
- 清空规则：`didPush :716–718`、`didReplace :727–728`、`_remove :802–826`、关闭标签 `:462–463`。
- 手势包裹点：`:497–503`；启动门控 `:251–270`；阅读器排除 `:272–274`。
- 入口：`window_frame.dart:396`、`:444–466`；`bookshelf_workspace.dart:133`、`:193–215`；`desktop_menus.dart:167–174`；`shortcut_registry.dart:113–115`（`workspace.forward`，Alt+Right）；`global_shortcuts.dart:26–27`。

零改动确认（`git diff --stat 7eab284^..46c895e` 实测为空）：`pubspec.yaml`、`pubspec.lock`、`lib/app_shell/workspace/workspace_records.dart`、`lib/app_shell/workspace/workspace_store.dart` —— 即持久化字段与工作区记录格式未变。

## 3. 命令与计数

环境：`export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897 no_proxy=127.0.0.1,localhost`；Flutter 走 `fvm` 3.47.7（`.fvmrc`）。

| 命令 | 结果（本机实测） |
|---|---|
| `(cd tool/code_audit && fvm dart pub get --enforce-lockfile)` | 退出码 0（先做此步，避免未解析依赖的假阳性） |
| `fvm flutter analyze --no-pub --fatal-infos --fatal-warnings` | **No issues found! (ran in 3.6s)** → 0 项（未新增） |
| `fvm flutter test test/app_shell --reporter compact` | **112 通过 / 0 失败 / 0 跳过**（`+112: All tests passed!`） |
| `fvm flutter test test/foundation --reporter compact` | **761 通过 / 10 失败 / 85 跳过**（`+761 ~85 -10: Some tests failed.`） |
| `git diff --check` | 退出码 0（干净） |
| `openspec validate --changes workspace-navigation-history` | `✓ change/workspace-navigation-history`（该命令实际校验全部活动 change：6 passed / 0 failed） |

`test/foundation` 的 10 项失败**全部**是既有环境问题，不是本 change 回归：8 项在 `test/foundation/js_callback_completion_test.dart`、2 项在 `test/foundation/js_immediate_callback_test.dart`，错误均为 `Invalid argument(s): Failed to load dynamic library 'libflutter_qjs_plugin.so': cannot open shared object file` —— 即本机缺 flutter_qjs 的 `js_*` 原生库。本 change 的六个提交未改动这两个文件，也未新增任何 `skip`；`test/foundation` 的 85 项跳过分布在本 change 未触及的用例中。

3.7 要求的保护回归逐个单独运行（均 0 失败 0 跳过）：

| 文件 | 通过数 |
|---|---|
| `test/app_shell/workspace_forward_history_test.dart` | 5 |
| `test/app_shell/workspace_navigation_ui_test.dart` | 5 |
| `test/app_shell/workspace_history_test.dart` | 1 |
| `test/app_shell/workspace_keyboard_test.dart` | 1 |
| `test/app_shell/keyboard_shortcuts_test.dart` | 10 |
| `test/app_shell/bookshelf_workspace_test.dart` | 1 |
| `test/app_shell/desktop_top_bar_test.dart` | 5 |
| `test/foundation/edge_back_gesture_test.dart` | 12 |
| 合计（同批一次跑） | 40（`+40: All tests passed!`） |
| 另：`test/foundation/shortcuts/shortcut_registry_test.dart` | 5 |

## 4. 平台限制（Windows/Linux 触控板未验证/不生效）

- **实现只观察 `PointerPanZoom*`**（`trackpad_swipe.dart:72–78` 的 `Listener` 只挂 `onPointerPanZoomStart/Update/End`），**不监听** `PointerScrollEvent`，也不监听 `PointerDownEvent` 单指针拖动。
- **macOS**：按 §1.2 的实测，双指滑动/滚动/捏合/翻页都投递 pan-zoom，手势有事件来源（但最终组件的实机仲裁未验收，见 §5）。
- **Windows/Linux**：按 `design.md §4`（`:61`）与本次实测结论，触控板的双指滚动以 `PointerScrollEvent` 投递；组件不监听该事件，因此**导航手势不会触发**。本机本次**未在 Windows/Linux 桌面接真实触控板实测**（Linux 桌面未启动 GUI 走查），所以只能表述为「按事件通道判定不生效」，不写成「已验证不生效」。
- **触屏/移动端**：不产生 pan-zoom 序列，单指手势也不被监听，同样不触发；本 change 不以移动端为设计中心。
- `tasks.md 5.3` 要求由 architect 在 `openspec/BACKLOG.md` 登记「Windows/Linux 触控板前进手势」待补项。截至 HEAD `46c895e`，`openspec/BACKLOG.md` 中**尚无该条目**（全库检索「触控板」仅命中 F4/释义行），需 architect 补登；本文件不代改 BACKLOG。

## 5. 手势仲裁实际观察

### 5.1 七条仲裁/排他条件与代码行号（`lib/foundation/trackpad_swipe.dart`）

| # | 条件 | 行号 | 依据 / 行为 |
|---|---|---|---|
| 1 | 只处理 `PointerPanZoom*`；`PointerScrollEvent` 与单指针拖动一律不看 | `72–78`（三个 pan-zoom 回调）；`:86` 记录起点 `position.dx` | §9 实测四类动作都是 pan-zoom；滚轮/`PointerScrollEvent` 永不触发导航 |
| 2 | 手势开始即求值 `enabled()`，不可用则整段取消 | `81–87`（`_start`：`_tracking = widget.enabled()`、`_cancelled = !_tracking`）；门控实现在 `desktop_workspace.dart:251–270` | 门控含：无任何可导航方向、`workspaceTabDragActive`、模态覆盖（`ModalRoute.isCurrent`）、本标签栈顶为非 `AppPageRoute` 的弹出路由、`NavigationAdmission.allows` |
| 3 | 捏合取消：`|scale − 1| > 0.02` | `91–94`（`scaleTolerance` 默认 0.02，见 `:29`） | 实测捏合 `scale` 到 1.72 / 0.59，`pan` 恒 (0,0) → 缩放中不导航 |
| 4 | 垂直主导排除：`|dy| >= |dx|` 不触发 | `110` | 实测上下滚 `pan.y` 186/365 对 `pan.x` ≤ 37 → 滚动不导航 |
| 5 | 水平阈值：`|dx| >= 80` 才成为候选 | `111`（`distance` 默认 80，见 `:28`） | 导航滑动 −89 即达阈值；gallery 翻页 286–399 同样达阈值 → 阈值是下限，**不是**区分器 |
| 6 | 非阅读器路由（排他） | `112–113`；路由判定 `desktop_workspace.dart:272–274`（`activeRouteRecord.kind == WorkspacePageKind.reader`） | 阅读器自带 pan-zoom 语义（`continuous_view.dart:1064–1080`），gallery/缩放/纵向连续整类排除 |
| 7 | 边缘起手：距窗口左/右边缘 ≤ 24px（排他） | `114–117`（`edgeWidth` 默认 24，见 `:27`；`_startX` 在 `:86`，窗口宽在 `:67` 取自 `MediaQuery.sizeOf`） | 与条件 6 取**与**（§9.2 建议的最保守方案）：非阅读器 **且** 边缘起手才导航 |

附加不变量：每次手势最多一次回调（`_fired`：`84` 置位、`99` 检查、`118` 落定），`PointerPanZoomEnd` 后 `_reset()` 清空累计（`126–131`）；方向映射在 `119–123`（`dx > 0` → 后退，`dx < 0` → 前进）。

### 5.2 实际观察到的结果

- **事件层（已观察，macOS，n=1 设备，2026-12-13）**：见 §1.2 四行原始数值。可确认「滚动在 macOS 上不是 `PointerScrollEvent`」，这是本次修订仲裁规则的事实基础；同时确认捏合与垂直滚动有可靠排他信号，而水平位移没有。
- **代码层（可复核，非设备观察）**：条件 6 取「非阅读器」后，阅读器内的纵向滚动、gallery 横向翻页、`photo_view` 缩放整类不进入判定，不依赖 `ScrollNotification`；条件 7 再把触发面收窄到窗口边缘 24px 起手。
- **未观察（必须如实标注）**：`46c895e` 落地后**没有**在真实触控板上观察最终组件的仲裁结果 —— `tasks 5.2` 仍未勾；`tasks 2.7` 未勾；`tasks 3.6` 要求的手势单元/widget 测试**没有对应测试文件**（`test/` 下无 `TrackpadSwipe` 引用，`git diff` 亦无相关测试文件）。因此本文件不能声称「gallery 翻页、缩放、纵向连续阅读三类冲突场景已各记录一次观察」。
- **已知残留风险（由代码推导，未经设备验证）**：条件 6 与 7 取「与」意味着**非阅读器页面**里从窗口边缘 24px 内起手、水平位移 ≥ 80px 的横向滚动载体（例如某页的横向轮播）仍可能被判定为导航；该取舍是 §9.2 明确接受的代价，需在 5.2 或后续触控板验收中专门看一眼。
- **前进语义的实际边界**：`forward()` 重新 `push(tab.route(target))`，页面现场由既有 `WorkspacePageBinding` / `WorkspaceViewState` 恢复机制负责，不保证还原被 pop 时未捕获的瞬时 UI 状态（与既有「返回后恢复现场」契约等价）；本 change 未引入第二套恢复机制（`design.md §6`）。
