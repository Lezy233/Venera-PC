# Proposal

## Why

书架侧栏收起后，导航与搜索入口一起消失：顶栏「Toggle bookshelf」只能把侧栏固定展开（改变布局并写入偏好），而全局搜索框只在 expanded 宽度存在；在 medium 宽度或已收起状态下，想快速搜索只能先展开侧栏、再点搜索，或者记快捷键。

owner 要求：折叠书架导航时也能快速打开搜索 —— 指针移到折叠键时，侧边栏悬浮展示（不改变布局、不改变偏好），从而一键够到「搜索」。

现状核对：

- `lib/components/bookshelf_workspace.dart` 在宽窗口且 `expanded == false` 时**完全不渲染**侧栏（`if (!immersive && ((!compact && expanded) || (compact && overlay)))`），没有悬停预览。
- compact 形态已有覆盖式侧栏（`ModalBarrier` + Escape/点击外部关闭），但那是「固定打开」的移动形态路径，且会改写 overlay 状态。
- 侧栏内容由 `buildBookshelfNavigation()` 提供，顶部第一个入口就是「Search」（`chrome.openGlobalSearch()`）。

## What Changes

- 宽窗口、侧栏已收起时，指针移入顶栏侧栏开关 SHALL 在短延迟内显示悬浮侧边栏预览；预览 MUST NOT 改变布局（内容区不位移）、MUST NOT 修改持久化偏好。
- 预览内 SHALL 包含完整导航与「搜索」入口；点击「搜索」SHALL 打开全局搜索并关闭预览（一次点击完成）。
- 指针离开预览区或按 Escape SHALL 关闭预览；从开关移动到预览面板期间 MUST 保持显示（宽限期），不得闪烁。
- 点击开关本身 SHALL 仍执行既有的「固定展开」；预览只是悬停临时态，不替代开关语义。
- 键盘等价：侧栏开关获得焦点时 SHALL 显示预览，用户可 Tab 进入面板；Escape 关闭并把焦点送回开关。
- 沉浸阅读、compact 断点、侧栏已展开时不显示预览；既有 compact 覆盖层与偏好持久化行为不变。
- 新增回归：悬停显示/离开关闭/宽限期、无布局位移、偏好零写入、预览内搜索一次点击生效、Escape 与焦点返回、immersive/compact 下不触发。

## Capabilities

### New Capabilities

- `shell/bookshelf-hover-preview`: 规定书架侧栏折叠态的悬停预览与快速搜索入口：触发条件、无副作用、关闭与键盘等价。

### Modified Capabilities

无。`design-system/desktop-shell` 的侧栏开关可见/禁用规则与 `workspace/tabs` 不受影响；本 change 只是给折叠态侧栏增加一个临时展示形态。

## Impact

- 影响 `lib/components/bookshelf_workspace.dart`（预览层与悬停/焦点计时）、`lib/components/desktop_top_bar.dart`（`DesktopBookshelfToggle` 悬停与焦点上报）、新增一个轻量 `ValueNotifier` 文件（避免改 `desktop_chrome.dart` 的中枢结构）。
- 测试影响：`test/app_shell/bookshelf_workspace_test.dart`、`bookshelf_matrix_test.dart`、`desktop_top_bar_test.dart`、`test/components/sidebar_presentation_test.dart`。
- 文案：无新增用户可见文案（复用 `Toggle bookshelf`、`Search`、`Collapse sidebar`/`Expand sidebar` 等既有词条）；若实现引入提示文案，必须补 zh_CN/zh_TW。
- 不改 `pubspec.yaml`/`pubspec.lock`；不改 `bookshelfExpanded` 偏好 key 与语义。

## Out of Scope

- 不做「点击内容区关闭预览」的遮罩拦截（预览无遮罩、不阻塞内容，指针离开即收）。
- 不改 compact 覆盖层（`ModalBarrier`、Escape、点击外部关闭）的既有契约。
- 不做侧栏宽度拖拽、自动隐藏计时器或「钉住预览」设置。
- 不为移动端设计悬停（移动端没有 hover）。
