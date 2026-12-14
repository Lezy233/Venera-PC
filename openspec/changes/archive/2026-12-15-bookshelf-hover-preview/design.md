# Design

## Context

`BookshelfWorkspace` 有两种侧栏形态：

1. **宽窗口固定侧栏**（`!compact && expanded`）：参与布局（`Positioned.fill(left: width)` 让出空间），与内容区以 1px `shellBorder` 分隔；
2. **compact 覆盖层**（`compact && overlay`）：`ModalBarrier` + `Positioned`，Escape/点击外部关闭，不改写宽窗口偏好。

收起时（`!compact && !expanded`）侧栏不渲染。开关有两处：

- 合并顶栏的 `DesktopBookshelfToggle`（`components/desktop_top_bar.dart`），通过 `chrome.toggleBookshelf`；
- `BookshelfWorkspace` 自带工具栏里的 `IconButton`（`showToolbar: true` 时，测试/非窗口宿主用）。

`toggle` 最终调用 `_toggle()`：compact 走 overlay，宽窗口翻转 `expanded` 并 `saveSetting('bookshelfExpanded')`。

侧栏内容由 `NaviPane.buildBookshelfNavigation()` 构造一次，传入 `BookshelfWorkspace.navigation`；其顶部是「Search」`TextButton.icon`（`chrome.openGlobalSearch()`）。

## Decisions

### 1. 预览状态用独立 notifier，不进 chrome 中枢

新增 `lib/components/bookshelf_preview.dart`：

```dart
final bookshelfPreviewPointer = ValueNotifier<bool>(false); // 指针在开关上
final bookshelfPreviewFocus = ValueNotifier<bool>(false);  // 开关持有焦点
```

理由：`DesktopChromeController` 是全局壳层中枢，已被多个 change 使用；把悬停瞬态放进 chrome 会增加耦合与通知风暴。开关只写这两个 notifier，`BookshelfWorkspace` 监听并决定是否渲染预览。文件小、可单测。

### 2. 预览触发条件（全部满足才显示）

- `!compact`（compact 已有覆盖路径）；
- `!expanded`（已固定展开时无需预览）；
- `!immersive`（沉浸阅读隐藏侧栏与相关 chrome）；
- 指针在开关上（`bookshelfPreviewPointer`）或开关持有焦点（`bookshelfPreviewFocus`）。

延迟：指针进入后 `AppMotion.fast`（160ms）显示，避免划过顶栏时闪烁。焦点触发不延迟（键盘用户意图明确）。

### 3. 预览层形态与关闭

- 用 `Stack` 内新增一个 `Positioned(left: 0, top: 0, bottom: 0, width: width)` 的预览层，位于内容之上、无 `ModalBarrier`；
- 视觉：`Material(color: scheme.shellSurface)` + 右侧 1px `shellBorder` + `AppShadows.floating(scheme)`（真正浮起时才用阴影，符合 `design-spec.md` §2.4/§4）；不改变内容区 `left` 偏移（无布局位移）；
- 关闭：指针离开预览区后延迟 `AppMotion.fast` 关闭（宽限期覆盖「从开关斜向移入面板」的空隙）；Escape 立即关闭；开关失焦且面板无焦点时关闭；
- 「指针离开开关 → 进入面板」期间不清除预览：离开开关时启动一个 `AppMotion.fast` 计时器，面板 `MouseRegion.onEnter` 取消计时器，`onExit` 重新启动。

### 4. 不抢焦点、不写偏好

预览出现时不调用 `requestFocus`（悬停不应移动键盘焦点）。面板本身可聚焦（`FocusScope`），供键盘用户 Tab 进入；预览的显示/关闭 MUST NOT 调用 `saveSetting`，因此 `bookshelfExpanded` 偏好不变。

### 5. 预览内容复用 `widget.navigation`

预览层直接渲染 `widget.navigation`（同一 Widget 实例），避免维护第二套导航列表导致入口漂移。注意这会产生第二个 Element/State：`buildBookshelfNavigation()` 目前是无状态的按钮列表（`TextButton.icon` + 导航项），两处渲染互不共享状态，可接受；测试需覆盖「预览里的搜索按钮可用」。

搜索点击后：调用 `chrome.openGlobalSearch()`（既有入口）→ 关闭预览（清除两个 notifier）→ 焦点交给搜索（由既有搜索打开逻辑负责）。若 `openGlobalSearch` 已包含聚焦行为，不重复实现。

### 6. 键盘等价与焦点返回

- 开关获得焦点 → `bookshelfPreviewFocus.value = true` → 预览显示（无延迟）；Tab 顺序应能进入面板（预览层在 Stack 中位于内容之上，需 `FocusTraversalGroup` 保持顺序：开关 → 预览面板 → 内容）。
- Escape：关闭预览，把焦点送回开关（记录 `FocusNode` 或 `primaryFocus`）；不触发全局 Escape 的其它语义。
- 开关失焦且焦点移入预览：保持显示（由面板 `Focus` 的 `onFocusChange` 维护）。

### 7. 既有形态不回退

- compact：不进入本预览逻辑，继续用 `overlay` + `ModalBarrier`；
- 固定展开：`expanded == true` 时不渲染预览；
- 沉浸：不渲染；
- 侧栏宽度、token、分隔线、动效时长沿用 `AppSizes.bookshelfWidth`、`AppSizes.hairline`、`AppMotion.fast`/`normal`，不新增尺寸字面量（`design-spec.md` §2.7 要求新 UI 先登记 token）。

## Risks / Trade-offs

- [悬停预览可能与「固定展开」混淆] → 预览无遮罩、指针离开即收，且点击开关仍走固定展开；文档与验收写明区别。
- [斜向移动时闪烁] → 160ms 宽限期 + 面板 `MouseRegion` 取消计时器；测试用假时钟覆盖。
- [预览层覆盖内容造成误点] → 只覆盖侧栏宽度，无遮罩；内容区点击不被拦截（预览之外仍可点）。
- [第二个 Element 导致状态分叉] → 当前导航无独立状态；若后续引入状态型导航，需在此改回复用同一可滚动内容或改为把预览作为唯一渲染点并隐藏固定侧栏（届时另立 change）。
- [额外渲染开销] → 仅在折叠 + 悬停/聚焦时构建，不常驻。

## Migration Plan

无数据迁移、无设置项。仅新增临时展示层与两个运行时 notifier；回滚删除预览层即可，偏好与布局不受影响。
