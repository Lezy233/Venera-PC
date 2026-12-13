# Design

## Context

- 每个标签是一个独立 `Navigator`（`_RuntimeTab.navigator`），路由为 `AppPageRoute`，页面记录为 `WorkspaceRouteRecord`。
- `_WorkspaceObserver` 维护 `liveRoutes`、`tracked`（Route → record）、`auxiliaryRoutes`，并在 `didPush` / `didReplace` / `didPop` / `didRemove` 中同步 `tab.record.routes`（可持久化的栈）。
- `DesktopWorkspaceState.back()` 只在 `NavigationAdmission.allows` 且 `canPop` 时 `maybePop()`。
- `DesktopChromeController` 是壳层状态中枢：`DesktopWorkspaceActions`（newTab/closeTab/nextTab/previousTab/back）由 `DesktopWorkspaceState` 注册；`window_frame.dart` 与 `bookshelf_workspace.dart` 的工具栏、`desktop_menus.dart` 的 macOS 菜单都从 chrome 读取动作。
- 手势现状：`foundation/edge_back_gesture.dart` 是单指针边缘手势（`app_page_route.dart`、`navigation_bar.dart` 使用）；`features/reader/continuous_view.dart` 已用 `PointerPanZoom` 做触控板滚动；`packages/photo_view` 用 pan-zoom 做缩放。

## Decisions

### 1. 前进历史是运行时结构，按标签隔离

在 `_RuntimeTab` 增加 `final forward = <WorkspaceRouteRecord>[];`（不写入 `WorkspaceTabRecord`，不参与持久化）。理由：

- 前进目标是「刚被后退掉的页面」，语义上是会话内状态；持久化会让重启后出现难以解释的前进目标。
- 与 `workspace/tabs` 的持久化契约解耦，避免改记录版本与迁移。

### 2. 后退时捕获，前进时重开

- `back()` 置 `_pendingBack = true`（每个 tab 一份），成功 `maybePop()` 后由 `_WorkspaceObserver.didPop`/`_remove` 检查该标记：命中则把 `tracked[route]` 的 `WorkspaceRouteRecord` 压入 `forward`（辅助页/临时预览不入栈），然后清标记。
- `forward()`：从 `forward` 末尾取记录，barrier 检查（`NavigationAdmission.allows`）后 `navigator.push(tab.route(record))`；push 成功后才出栈，失败则保留。
- 任何 `didPush`（除 forward 自身触发的 push）清空 `forward`；`didRemove`/`didReplace`/根导航 `popUntil` 同样清空。清空后在 `_changed()` 里刷新可用性。
- `didPop` 里区分「用户后退」与「程序 pop」：只有 `_pendingBack` 命中才入栈，`NaviPane.updatePage` 的 `popUntil`、路由被系统移除等不入栈。`_pendingBack` 在 `didPop` 之后立即清空；若 `maybePop` 被页面的 `PopScope` 拒绝（无 pop 发生），用 `addPostFrameCallback` 兜底清除，避免污染下一次 pop。

### 3. 可用性状态发布到 chrome

`DesktopWorkspaceActions` 增加 `forward`，`DesktopChromeController` 增加：

```
bool get canGoBack;
bool get canForward;
void setNavigationAvailability({required bool canGoBack, required bool canForward});
```

在 `_changed()` / `_scheduleSync()` / 标签激活后刷新（`navigator.canPop()` 与 `forward.isNotEmpty`）。

- 顶栏与书架工具栏：Back / Forward 都是 `IconButton`，不可用时 `onPressed: null`，颜色走 `scheme.disabledForeground`（`design-spec.md` §2.6、§7.1：不可用要禁用并可见，不得消失）。
- 菜单：`onSelected` 为 `null` 时 `PlatformMenuItem` 自动禁用（既有「Left sidebar」就是这么做的），Back / Forward 共用该模式。
- 快捷键：动作仍可解析，但执行时由 `back()`/`forward()` 内部判空（无操作），避免禁用态与快捷键行为不一致。输入框聚焦/快捷键捕获的保护沿用 `_GlobalShortcutManager` 现有逻辑。

### 4. 手势：独立组件 + 明确的冲突仲裁

新增 `lib/foundation/trackpad_swipe.dart`：

```
TrackpadSwipeDetector(
  onBack: ..., onForward: ...,
  enabled: () => ...,   // 由工作区按当前状态提供
  child: ...,
)
```

实现要点：

- 只用 `Listener` 的 `onPointerPanZoomStart/Update/End`；**不监听** `PointerScrollEvent`（滚轮）与 `PointerDownEvent` 单指针拖动。因此文字选择、拖动窗口、单击/双击都不受影响。
- 累计 `event.pan`：`|dx| >= 80` 且 `|dx| >= 2 * |dy|` 才判定；`panZoom.scale != 1.0` 视为缩放，取消本次判定。
- 冲突抑制：组件内部包一层 `NotificationListener<ScrollNotification>`，若本次手势期间出现横向滚动（`notification.metrics.axis == Axis.horizontal` 且 `ScrollUpdateNotification`），标记 `_consumed = true`，结束时不再导航。这样 gallery 模式横向翻页、横向列表滚动优先于导航。
- 额外抑制条件（由 `enabled` 回调与内部状态共同保证）：弹出菜单/对话框打开（用 `ModalRoute.of` + 路由是否覆盖或有 overlay）、`workspaceTabDragActive.value == true`、沉浸阅读隐藏工作区时按现有规则仍允许（阅读器的横向滚动已被上一条抑制）。
- 平台范围：macOS 触控板产生 pan-zoom；Windows/Linux 的触控板滚动走 `PointerScrollEvent`，本组件不监听，故不触发（在 delivery 中记录该限制，并登记为 BACKLOG 待补项而非假装修好）。

### 5. 阈值与方向

- 右滑（`dx > 0`）= 后退；左滑（`dx < 0`）= 前进。判定后立即调用一次，忽略同一序列的后续事件；`onPointerPanZoomEnd` 后重置累计。
- 只有 `canGoBack` / `canForward` 为真时才调用回调；不可用时手势无任何反馈（不做动画、不弹提示）。

### 6. 与 `workspace/tabs` 的关系

前进重开页面走既有 `tab.route(record)`，页面现场由 `WorkspacePageBinding`/各页面 `WorkspaceViewState` 的既有恢复机制负责。明确：前进恢复的是**页面及其持久现场**，不保证恢复「被 pop 掉时未捕获的瞬时 UI 状态」；这与既有「返回后恢复现场」的契约等价，不新增第二套恢复机制。

## Risks / Trade-offs

- [前进后页面是新实例，用户可能期待完全还原] → 与既有返回/重启恢复一致；在 spec 里写清「恢复由页面既有现场机制负责」，交付说明给出实际观察。
- [误判手势可能吞掉横向滚动] → 用 ScrollNotification 抑制 + 水平主导 + 80px 阈值；阈值与仲裁都有单元/widget 测试。
- [`_pendingBack` 标记泄漏导致下一次程序 pop 被误记为前进] → 帧末兜底清除 + 「新导航清空 forward」+ 测试覆盖「PopScope 拒绝后退」场景。
- [禁用后退会改变既有可用性视觉] → 行为等价（原先在根部点击也无效果）；若 owner 不接受，可只禁用前进，但需在 design 记录并在验收时确认。
- [Windows/Linux 触控板不生效] → 明确平台限制，不写「已支持全平台」。

## Migration Plan

无数据迁移。新增运行时历史与入口；回滚只需移除按钮/菜单/动作与手势组件，不改任何持久化结构。

## 9. 2026-12-13 macOS 触控板实测（owner 提供，n=1 设备）

在 macOS 上用临时全局 pointer 路由探针采集，四类动作的原始序列已由 owner 回传。要点：

| 动作 | 事件类型 | 典型数值 |
|---|---|---|
| 双指左右滑 | `PointerPanZoomStart/Update/End` | `scale=1.0` 恒定；`pan.x` 从 -2 累积到 **-89 / -117 / -149 / -178**，`pan.y` 绝对值 ≤ 3 |
| 双指上下滚 | `PointerPanZoom*`（**不是** `PointerScrollEvent`） | `pan.y` 从 -7 累积到 **-186**，反向一次到 **+365**；`pan.x` ≤ 37 |
| 双指捏合缩放 | `PointerPanZoom*` | `pan=(0,0)`，`scale` 1.01 → **1.72**（放大）与 0.97 → **0.59**（缩小） |
| gallery 横向翻页 | `PointerPanZoom*` | `scale=1.0`；`pan.x` 达 **+286 / +399**，也有 -198 / -181 |

### 9.1 对 §2.7 的三条影响

1. **「手势期间横向 `ScrollNotification` 抑制」在 macOS 上是死条款。** 触控板在 macOS 上根本不产生 `PointerScrollEvent`——滚动也是 pan-zoom。这条只能作为其它平台兜底，不能作为 gallery 排他判据。
2. **80px 阈值无法区分导航手势与 gallery 翻页。** 导航滑动到 -89 就够阈值，而 gallery 翻页单次到 286–399，同样水平主导、同样 `scale=1.0`。仅凭事件形状和位移，两者不可分。
3. **垂直方向判据可靠。** 上下滚动 `|dy|` 远大于 `|dx|`（186/365 vs ≤ 37），`|dy| ≥ |dx|` 即可排除滚动；捏合缩放 `pan` 恒为 0 且 `scale` 明显偏离 1，`|scale-1| > 0.02` 即可排除缩放。

### 9.2 修订后的仲裁规则（实施 2.7 时以本节为准）

1. 只处理 `PointerPanZoom*`；整段手势内出现 `|scale - 1| > 0.02` → 取消。
2. `|dy| ≥ |dx|` → 不触发（垂直滚动）。
3. `|dx| ≥ 80` 且水平主导 → 候选触发。
4. **必须新增排他条件**（原设计缺失）：满足下列之一才允许触发——
   - 当前路由不是阅读器（阅读器自带 pan-zoom 语义，见 `continuous_view.dart:1064-1080`）；
   - 或手势起点距窗口左/右边缘 ≤ 24 逻辑像素（边缘起手）。
   两者取「或」会让 gallery 内的边缘滑动仍可能触发；取「与」则最保守。**建议默认「非阅读器路由」+「边缘起手」取与**，并在 delivery 中记录这条取舍。
5. 每次手势最多触发一次回调；`PointerPanZoomEnd` 后重置。

> 本节替代 tasks 2.7 中「阈值 80px、水平 2:1 主导、scale != 1 取消、手势期间横向 ScrollNotification 抑制」的原写法；原写法的前三条与实测一致，第四条不可用。
