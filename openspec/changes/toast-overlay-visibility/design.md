# Design

## 1. 现状与证据

### 1.1 代码链路

```
context.showMessage(message)
  └─ _showMessageHandler  (lib/main.dart:67 注册)
       └─ showToast(context:)              lib/components/message.dart:15
            └─ context.findAncestorStateOfType<OverlayWidgetState>()   :26
                 └─ OverlayWidgetState.showToast()                     :150
                      ├─ overlayKey.currentState == null → return      :159
                      ├─ _toasts.add(record) + 2s Timer
                      └─ _ensureToastEntry() → overlayKey.currentState.insert(entry)  :181
                           └─ _ToastStack → Positioned(bottom: 24) → _ToastOverlay
```

`OverlayWidget` 挂载点：`lib/main.dart:437`，位于 `MaterialApp.builder` 内，包裹 builder 收到的 `widget`。

### 1.2 实测（2026-12-13，Linux debug 构建 + niri-stage）

临时 `debugPrint` 探针（已还原）：

```
[toast-probe] ctx=Builder state=true msg=无效页码
[toast-probe] state.showToast overlay=true msg=无效页码
[toast-probe] stack build size=Size(762.0, 952.0) bottom=24.0 toasts=1
[toast-probe] toast at=Offset(333.0, 889.0) size=Size(96.0, 35.0)
              bg=Color(0.9451,0.9412,0.9608) fg=Color(0.1843,0.1882,0.2039)
```

- 布局正确：`(333,889)`、`96x35`，完全在 `762x952` 视口内。
- 颜色对比强烈：近白底 + 深灰字，暗色主题下应当非常显眼。
- 绘制缺失：300 帧 `grim` 连拍（间隔 0.05–0.15s，覆盖触发前后 15s+）与首帧逐帧比较，最大差异 391 像素，且集中在输入框光标闪烁区；toast 区域零像素变化。
- 无异常：`/tmp/app-probe*.log` 中无 exception / overflow / assert。

结论：**toast 被布局但不被绘制**，即它的绘制层级在覆盖该区域的页面之下。

### 1.3 为什么测试没发现

`test/features/comic_widgets/comic_list_test.dart` 在 setUp 里 `registerShowMessageHandler((_, message) => messages.add(message))`，断言的是回调收到字符串。整条 `showToast → Overlay → 绘制` 链路不在测试范围内。

## 2. 候选方案

### 方案 A：把 `OverlayWidget` 提到 Navigator 之上

确保 `OverlayWidget` 包裹的是 Navigator 本身（而非其子内容），使 toast entry 与路由 entry 处于同一 Overlay 且顺序在后。

- 优点：单点改动，语义清晰，所有消息来源统一受益。
- 风险：`OverlayWidget` 目前位于 `MaterialApp.builder` 内，builder 的 child 是否就是 Navigator 需要实证（1.2 只证明了「找得到 State」，没证明绘制顺序）。改动位置靠上，影响面大。

### 方案 B：把 toast entry 插入根 Overlay（推荐）

`showToast` 改为在根 Navigator 的 `Overlay` 上插入 entry：

```dart
final overlay = Navigator.of(context, rootNavigator: true).overlay;
overlay?.insert(entry);
```

- 优点：改动局限在 `message.dart`；根 Overlay 天然在所有路由之上；不需要移动 `OverlayWidget`，`main.dart` 零改动。
- 风险：entry 的生命周期要绑在 `OverlayWidgetState` 上（2s 计时器与 dispose 时移除），否则页面销毁会留下悬挂 entry；需要保证 `overlay` 拿不到时降级为当前行为而不是抛错。

### 方案 C：改用 ScaffoldMessenger / SnackBar

- 否决：视觉与现有 toast 不一致；需要每个页面有 Scaffold；改造面远大于问题本身。

## 3. 决策

采用 **方案 B**，并保留方案 A 作为兜底：若实测发现根 Overlay 也拿不到（例如某些 shell 下 rootNavigator 尚未挂载），再评估 A。

## 4. 实现要点

1. `showToast` 优先取 `Navigator.of(context, rootNavigator: true).overlay`；取不到时退回 `OverlayWidgetState` 的 `overlayKey`，两者都拿不到则静默返回（保持现有容错）。
2. entry 的移除仍由 `OverlayWidgetState` 统一管理（`_toasts` / `_removeToast` / `dispose`），避免两处计时器。
3. 保留 `Positioned(bottom: 24)` 与 `Align.bottomCenter`；若根 Overlay 的尺寸与窗口不一致，需改用 `MediaQuery` 兜底。
4. toast 外层 MUST 用 `IgnorePointer` 包裹，保证不拦截指针。

## 5. 测试策略

结构性断言，不依赖 golden：

- **无 Navigator 祖先**：`find.ancestor(of: find.byType(ToastCard), matching: find.byType(Navigator))` 为空。
- **在视口内**：`tester.getRect(...)` 的 bottom 小于视口高度，且 left/right 不越界。
- **两个来源各一条**：普通页面 `context.showMessage` 与 `showDialog` 内 `context.showMessage`。
- **生命周期**：`tester.pump(Duration(seconds: 2))` 后 toast 消失；连续两条时纵向堆叠。
- **不拦截**：toast 显示期间点击其覆盖区域，指针事件仍到达底层控件。

## 6. 风险

- 根 Overlay 与窗口尺寸不一致时定位漂移 —— 用 `MediaQuery.size` 断言兜住。
- `OverlayWidgetState.dispose` 与根 Overlay 销毁顺序不一致可能抛「entry already removed」—— 移除前判空并 try/catch。
- 该改动影响全部消息调用点，需要一次全量 `flutter test` 作为回归。
