# Proposal

## Why

macOS 侧边标签栏形态此前把原生 `NSWindow` 标准窗口按钮交给 AppKit 异步定位到侧栏头部 `(26, 26)`（`setTrafficLightsVisible` + `setTrafficLightsCenter` 通道与窗口通知复贴）。折叠/展开切换时，通道调用、窗口布局通知与 AppKit 复贴都在后续 main runloop 回合发生，红绿灯无法在切换首帧就落在规定位置，而是先出现在默认位置/错误位置、随后才位移到目标，观感上是「先加载再跳动」。

owner 要求恢复 Alma 手绘扁平红绿灯（此前 T6:L 的 Flutter 自绘方案，已在 T6:M 被原生方案撤回并在 `038b03e` 消失）；手绘圆点位于侧栏头部 widget 树内，随悬浮面板滑入/滑出在同一帧、同一动画内移动，天然消除可见的异步定位与位移。

owner 2026-12-28 反馈：指针移到红绿灯上的期待是**原生窗口管理悬停菜单**（如图：绿钮的 Move & Resize / Fill & Arrange / Full Screen / Move to …），而不是普通文字 Tooltip「缩放」。因此保留自绘圆点为唯一可见外观，同时把原生标准按钮作为**近零透明度的命中层**叠放在三枚圆点正中：不显示原生外观、可见层永不跳动，但保留 AppKit 原生绿钮悬停菜单与原生红/黄/绿窗口动作。

owner 2026-12-28 二次反馈：原生菜单已出现，但指针移到红绿灯上仍缺少对应的**悬停动画**——常见效果为圆点颜色变暗并显示「关闭」「最小化」「最大化」图标。透明命中层挡在 Flutter 前面，Flutter 收不到 hover 事件；因此由 AppKit 在透明命中层上跟踪指针进入/离开并经通道向 Dart 回传悬停状态，自绘圆点在悬停时以既有 `AppMotion.fast` 动画变暗并淡入对应图标（× / − / ⤢），离开后恢复。

## What Changes

- `DesktopSidebarHeader` 在 macOS 侧边标签栏形态保持 Flutter 自绘扁平红绿灯：三枚实色圆点（关闭 `#FF5F57`、最小化 `#FEBC2E`、缩放 `#28C840`，直径 12、间隙 8、无渐变/描边/阴影），位于侧栏面板内距上/左各 12，与导航控件同一垂直中心线，导航控件仍从面板内 80 起；移除普通 `Tooltip` 气泡，保留 `Semantics` 与 Flutter 点击兜底动作。
- 原生交互层：侧栏头部可见（展开、悬停预览、紧凑覆盖）时，原生标准按钮以近零 alpha、可命中状态叠放在三枚圆点的精确中心 `(26,26)/(46,26)/(66,26)`，指针悬停绿点触发原生窗口管理菜单，点击执行原生关闭/最小化/缩放；侧栏折叠胶囊或沉浸阅读时原生按钮隐藏；顶部标签栏形态恢复原生默认位置与可见外观。
- 原生定位只作用于不可见的命中层（恢复 AppKit 坐标换算与通知复贴），不绘制可见原生按钮，因此不产生可见位移；显隐与叠放合并为单一原子通道 `setTrafficLightsState`（一次调用同时给出 visible 与 3 个叠放中心），避免分两次调用时在中间帧以可见外观闪出原生按钮；`DesktopTrafficLights.applyState` 按快照去重。
- `BookshelfWorkspace` 在侧边形态按侧栏表面显隐同步原子状态。
- 悬停视觉反馈：原生透明命中层在 overlay 激活且可见时安装 `NSTrackingArea`，指针进入/离开红绿灯命中区经 `venera/method_channel` 的 native→Dart 事件 `trafficLightsHover(bool)` 回传；Dart `DesktopTrafficLights.hovered` 通知自绘圆点，悬停时整组圆点以 `AppMotion.fast` 动画向 `ColorScheme.scrim` 变暗并淡入对应图标（关闭 ×、最小化 −、最大化 ⤢），离开/隐藏/切顶部立即复位并停止跟踪；图标与变暗色走主题语义色，不新增硬编码颜色。
- 登记设计例外 E-20（macOS 系统红绿灯平台语义色），同步 `design-spec.md` v0.16 与设计一致性门禁白名单，更新相关契约测试。

## Capabilities

### Modified Capabilities

- `design-system/desktop-shell`：侧栏头部与 macOS 红绿灯要求改为「自绘扁平可见圆点 + 原生透明命中层（原生悬停菜单与窗口动作）、首帧同步定位、原生不作为可见外观出现」。
- `workspace/vertical-tabs`：侧边标签模式的平台顶栏适配改为自绘红绿灯随侧栏头部显隐，原生红绿灯仅在顶部标签栏形态以可见外观显示；侧边形态保留透明命中层。

## Impact

- `lib/components/desktop_top_bar.dart`、`lib/components/desktop_traffic_lights.dart`、`lib/components/bookshelf_workspace.dart`、`lib/design_system/tokens.dart`、`assets/translation.json`
- `macos/Runner/AppDelegate.swift`
- `design-spec.md`（§4 侧栏头部、§8 例外 E-20）
- `test/app_shell/desktop_top_bar_test.dart`、`test/app_shell/workspace_side_platform_header_test.dart`、`test/app_shell/workspace_traffic_lights_test.dart`、`test/app_shell/workspace_floating_nav_test.dart`、`test/components/desktop_traffic_lights_test.dart`、`test/design/design_consistency_rules.dart`
