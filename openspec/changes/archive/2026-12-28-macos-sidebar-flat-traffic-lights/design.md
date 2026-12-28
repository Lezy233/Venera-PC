# Design

## Context

- 现状锚点（本轮修订前）：卡 A 已把 `DesktopSidebarHeader` 改为 Flutter 自绘 `DesktopSidebarTrafficLights`（三枚圆点 + `Tooltip` + `windowManager` 动作），卡 B 已删除 `AppDelegate.swift` 的原生定位代码并把侧边形态原生按钮全程 `isHidden=true`。可见位移问题已解决，但 owner 2026-12-28 指出普通 `Tooltip`「缩放」不等同于预期——他要的是原生窗口管理悬停菜单（Move & Resize / Fill & Arrange / Full Screen / Move to …）。
- 关键事实：原生绿钮的窗口管理菜单由 AppKit 标准按钮提供，纯 Flutter 自绘节点无法产生该菜单。原生标准按钮在侧边标签栏形态仍位于窗口标题栏层级，可通过 `frame` 移到侧栏面板坐标；旧实现（HEAD `8c35eed` 中的 T6:N 代码）已有按屏幕坐标换算精确摆放每个按钮、记录/恢复默认 frame、通知复贴的完整逻辑。
- `BookshelfWorkspace` 已有 `_sidebarSurfaceVisible`（固定侧栏/紧凑覆盖/悬停预览）与 `_sidebarReveal` 动画；`_trafficLightsVisible` 当前被卡 A 改为 `chrome?.sideTabBar != true`。
- 原生 `NSView.hitTest` 不检查 `alphaValue`，近零 alpha 的标准按钮仍可接收鼠标命中与悬停跟踪，从而触发原生悬停菜单与点击动作；可见像素由 Flutter 圆点提供。

## Decisions

### D1. 两层模型：Flutter 可见圆点 + 原生近零 alpha 命中层

- 可见层：`DesktopSidebarHeader` 内的 `DesktopSidebarTrafficLights` 仍是唯一可见红绿灯，位于侧栏头部 widget 树内，随面板滑入/滑出同帧移动；首帧即定位，无可见异步跳变。
- 交互层：侧栏头部可见时（侧边标签栏形态的展开、悬停预览、紧凑覆盖），原生 `NSWindow` 三个标准按钮保持「未隐藏、未禁用」且设 `alphaValue` 接近 0（0.001，肉眼不可见、仍可命中），分别摆到圆点精确中心 `(26,26)`、`(46,26)`、`(66,26)`（按按钮 `bounds` 中心对位，不保留原生 23pt 间距，因为必须与圆点逐一重合）。这样指针悬停绿点会命中透明绿钮并弹出原生窗口管理菜单；点击红/黄/绿走 AppKit 原生窗口动作（与系统一致）。
- 侧栏折叠胶囊或沉浸阅读（`_sidebarSurfaceVisible` 为 false）时：原生按钮 `isHidden=true` 且清空 overlay（恢复默认 frame、alpha 1）；不显示任何红绿灯。
- 顶部标签栏形态：`overlay=null`、`visible=true`，原生按钮恢复默认 frame 与 `alpha=1` 并显示（与现状一致）。
- 原生定位的异步复贴只影响不可见的命中层，因此不产生可见位移；Flutter 自绘层仍保证首帧正确。

### D2. 几何、token 与设计例外

- `AppSizes`：`trafficLightSize=12`、`trafficLightSpacing=8`、`trafficLightLeadingInset=12`（`macTrafficLightsWidth` 已删除；顶部形态 `window_frame.dart` 的 68 为独立原生留白字面量）。
- 圆点组宽 `12*3 + 8*2 = 52`；`DesktopSidebarHeader` macOS 分支 = `Padding(left: 12)` + 圆点组 52 + `AppSpacing.lg=16` → 导航控件起点面板内 80；面板 `AppSpacing.sm=8` 内嵌、行高 `titleBarHeight=36` → 圆点中心窗口内容坐标 `(26,26)/(46,26)/(66,26)`，距面板上/左各 12，与导航控件同中心线。
- `DesktopSidebarHeader` 提供唯一几何来源：`static const List<Offset> trafficLightCenters = [Offset(26,26), Offset(46,26), Offset(66,26)]`（由 `AppSpacing.sm + AppSizes.trafficLightLeadingInset + AppSizes.trafficLightSize/2` 与 `trafficLightSize + trafficLightSpacing` 推导，不用 magic number 重复）。
- 颜色：关闭 `#FF5F57`、最小化 `#FEBC2E`、缩放 `#28C840`，纯色扁平圆点，无渐变/描边/阴影，hover 不改色；设计例外 **E-20**（`design-spec.md` §8），`test/design/design_consistency_rules.dart` 的 `hardcoded_color_literal` 白名单 `desktop_top_bar.dart` `maxMatches: 3`。
- 移除 `_TrafficLightDot` 的 `Tooltip` 包裹；保留 `Semantics(button: true, label: ...)`（`Close`/`Minimize`/`Zoom` 走 `.tl`，zh_CN/zh_TW 词条保留供语义标签）与 Flutter 点击兜底（close→`windowManager.close()`、minimize→`windowManager.minimize()`、zoom→`isMaximized()` 切换 `unmaximize`/`maximize`），在无原生命中层时仍可用。

### D3. 原子状态通道与协作

- 单一原子通道（防单帧可见闪烁）：若显隐与叠放分两次 MethodChannel 调用，展开时「先 visible=true」会在 overlay 生效前的中间帧以 alpha=1、默认 frame 露出原生按钮，重现可见跳变。因此合并为一个原子调用 `setTrafficLightsState`：参数 `{visible: bool, centers: null | [{'x': double, 'y': double} × 3]}`（close/minimize/zoom 顺序的窗口内容坐标中心）；AppKit 在一个 `applyTrafficLightsState` 内同时完成显隐、alpha 与叠放定位。
- `DesktopTrafficLights`：
  - `static const String method = 'setTrafficLightsState'`（取代 `setTrafficLightsVisible`/`setTrafficLightsOverlay` 两个旧通道，二者不再存在）。
  - `void applyState({required bool visible, List<Offset>? centers})`：macOS 限定；`centers` 非空必须恰好 3 个中心（否则不调用不改变原生状态）；按 `(visible, centers 值)` 快照去重（首次必发）；载荷 `{'visible': visible, 'centers': centers == null ? null : [{x,y}×3]}`；同步/异步失败静默。
- `DesktopSidebarHeader`：保持 Stateless；macOS 分支渲染自绘圆点（无 Tooltip），无生命周期/`_holders`；`trafficLightCenters` 常量供工作区与测试引用。
- `BookshelfWorkspace`：
  - `_trafficLightsVisible => chrome?.sideTabBar != true || _sidebarSurfaceVisible`（顶部形态 true；侧边形态在头部可见的展开/预览/紧凑覆盖为 true，折叠胶囊/沉浸为 false）。
  - `_trafficLightsOverlay => chrome?.sideTabBar == true && _sidebarSurfaceVisible ? DesktopSidebarHeader.trafficLightCenters : null`。
  - `_syncTrafficLights()` 调用 `_trafficLights.applyState(visible: _trafficLightsVisible, centers: _trafficLightsOverlay)`；在 `_scheduleSync`、预览显示/隐藏、dispose（`applyState(visible: true, centers: null)`）处调用；保留其余 `_syncTrafficLights()` 调用点。
- `AppDelegate.swift`（以 HEAD `8c35eed` 的 T6:N 定位逻辑为参考恢复，再改造）：
  - 通道：替换为单一 `setTrafficLightsState` 分支：参数必须为 map，含 bool `visible` 与 `centers`（nil/NSNull 或 3 个 `{x,y}`）；非法参数返回 `FlutterError(code: "INVALID_ARGUMENTS", …)`；`DispatchQueue.main.async` 后取 `mainFlutterWindow` 调 `setTrafficLightsState(visible:centers:window:)` 并返回结果。
  - 状态：`trafficLightsVisible`（默认 true）、`trafficLightsOverlayCenters: [CGPoint]`（空=无叠放）、`trafficLightsDefaultFrames`、观察者与合并 reapply 标志。
  - `setTrafficLightsState(visible:centers:window:)`：一次调用内原子更新：进入 overlay（原空、新非空）且无默认 frames 记录时先 `captureTrafficLightsDefaultFrames`；离开 overlay（原非空、新 null）时 `restoreTrafficLightsDefaultFrames` 并清空基线；写入 `trafficLightsVisible` 与新 centers；安装观察者；调用一次 `applyTrafficLightsState(window:)`。不产生「已可见但 alpha 仍为 1 / 位置尚未叠放」的中间状态。
  - `applyTrafficLightsState(window)`：对 close/minimize/zoom 依次设置 `isHidden = !trafficLightsVisible`、`alphaValue = overlayActive ? 0.001 : 1`；overlayActive 时按与 T6:N 等价的屏幕坐标换算把每个按钮 `bounds` 中心放到对应中心（仅在偏差 ≥0.01pt 时写 `frame`，避免 `didUpdate` 循环/漂移）；无 overlay 时不再写 frame。隐藏与透明均不设 `isEnabled=false`。
  - 观察者：保留 `didResize/didUpdate/didBecomeKey/didBecomeMain/didChangeScreen/didDeminiaturize/didEnterFullScreen/didExitFullScreen`，`scheduleTrafficLightsReapply` 条件 `(!trafficLightsOverlayCenters.isEmpty || !trafficLightsVisible)`，下一主循环回合合并调用 `applyTrafficLightsState`；`willTerminate` 移除。
  - 不再绘制可见原生按钮（alpha 近零），默认 frames 仅在离开 overlay/切换顶部时恢复。

### D4. 契约与测试

- `design-spec.md` 升 v0.15：§4 侧栏头部条款改为「自绘可见圆点 + 原生近零 alpha 命中层提供原生绿钮悬停菜单与窗口动作」，移除「普通 Tooltip 作为提示」与「原生全程隐藏/不得定位」旧句；§8 E-20 保持（仍为 3 处平台语义色）。
- 规格 delta 更新：`desktop-shell` 的 ADDED 需求改述透明原生命中层与原生悬停菜单；`vertical-tabs` 的 MODIFIED 需求说明侧边形态原生按钮不作可见外观、可作为透明命中层。
- 测试更新：
  1. `DesktopSidebarTrafficLights` 不再有 `Tooltip`（`find.byType(Tooltip)` 内无圆点提示），保留 `Semantics` 标签与点击兜底动作；
  2. `DesktopTrafficLights.applyState`：payload 为 `{'visible': bool, 'centers': 3 个 {x,y} 或 null}`、按快照去重、非法长度不调用、非 macOS 零调用、失败静默；
  3. 工作区：展开/预览/紧凑覆盖发单次 `setTrafficLightsState({'visible': true, 'centers': [{26,26},{46,26},{66,26}]})`；折叠胶囊/沉浸发 `{'visible': false, 'centers': null}`；顶部形态 `{'visible': true, 'centers': null}`；dispose 恢复 `{'visible': true, 'centers': null}`；断言任何时刻不存在分开的 visible/overlay 两次调用（无中间可见窗口）；
  4. 头部几何/颜色/语义/拖拽不冒泡沿用并更新；
  5. 全仓不再引用 `setTrafficLightsCenter`/`alignCenter`/`centerMethod`/`macTrafficLightsWidth`/`sidebar-traffic-lights-slot`；`setTrafficLightsVisible`/`setTrafficLightsOverlay` 不再作为独立通道存在，新通道为 `setTrafficLightsState`。
- 卡 C 的 delivery.md 为上一轮收口记录，最终验证卡需更新/追加本轮修订后的交付说明。

### D5. 悬停视觉反馈（2026-12-28 二次反馈）

- 为什么需要原生回传：透明原生命中层（alpha 0.001）在 Flutter 视图之上接收鼠标事件，Flutter 自身 `MouseRegion` 收不到进入/离开，因此悬停状态必须由 AppKit 检测后经通道回传。
- AppKit 侧（`AppDelegate.swift`）：
  - 保存 `methodChannel` 引用（`applicationDidFinishLaunching` 赋给实例属性），新增 `setTrafficLightsHover(_ hovered: Bool)`：与上次值去重后 `methodChannel?.invokeMethod("trafficLightsHover", arguments: hovered)`。
  - 在 overlay 激活且 `trafficLightsVisible` 时，为 close/minimize/zoom 三个标准按钮各安装一个 `NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: hoverTracker, userInfo: ["index": i])`（或等价单组跟踪）；用一个 `TrafficLightHoverTracker: NSObject` 持有进入的索引集合，`mouseEntered` 加入索引、`mouseExited` 移除索引，集合由空变非空 → `setTrafficLightsHover(true)`；由非空变空 → `false`。隐藏/overlay 清空/窗口失去 key/teardown 时移除 tracking areas 且 `setTrafficLightsHover(false)`。安装/移除必须幂等，按钮位置复贴不影响已装 tracking area。
  - 顶部标签栏形态（overlay 为空）不装 tracking；原生可见按钮自身系统 hover 行为不变。
- Dart 侧（`desktop_traffic_lights.dart` / `desktop_top_bar.dart`）：
  - `DesktopTrafficLights` 新增 `static final ValueNotifier<bool> hovered = ValueNotifier<bool>(false)` 与 `static void ensureHoverHandler()`：在共享 `channel` 上注册 `setMethodCallHandler`，仅处理 `trafficLightsHover`（bool → `hovered.value`），其它方法抛 `MissingPluginException`；重复调用幂等。`applyState` 在 macOS 且首次调用时确保 handler 已装；`applyState` 隐藏/清空 overlay 时（`!visible || centers == null`）把 `hovered.value` 复位为 false。
  - `DesktopSidebarTrafficLights`（可保持 Stateless）用 `ValueListenableBuilder<bool>(valueListenable: DesktopTrafficLights.hovered, ...)` 包裹三枚圆点：`hovered == true` 时整组圆点：
    * 填充色 = `Color.lerp(baseColor, scheme.scrim, 0.18)`（变暗，走主题 `ColorScheme.scrim`，不新增硬编码色/E-20 仍只 3 处）；
    * 圆点中心淡入图标（`AnimatedOpacity` / `AnimatedScale`，时长 `AppMotion.fast` = 160ms，曲线 easeOut，图标尺寸 8/8/7）：关闭 `Icons.close`、最小化 `Icons.remove`、缩放 `Icons.open_in_full`（⤢），颜色 `scheme.scrim.withValues(alpha: 0.72)`；
    * 圆点外径/间距/位置/Semantics/onTap 兜底不变，无 Tooltip。`hovered == false` 动画回到三原色与无图标。
  - hover 只改变视觉，不改变点击/原生菜单行为（原生层仍处理点击与绿钮菜单）。
- 测试：更新 `desktop_top_bar_test.dart` / `desktop_traffic_lights_test.dart` 等：模拟 native→Dart 调用或设置 `DesktopTrafficLights.hovered.value`，断言悬停显示三图标（`Icons.close/remove/open_in_full`）、圆点颜色变为暗色、离开后恢复、动画时长/过渡存在、无 Tooltip、Semantics/onTap 不变；`applyState(visible:false/centers:null)` 复位 hovered；`ensureHoverHandler` 幂等与未知方法 `MissingPluginException`。`AppDelegate` 行为（tracking 事件→通道 bool）由 `swiftc -parse` + owner 实机验证。
- `design-spec.md` 升 v0.16 补悬停变暗 + 图标动画要求；delta spec 新增第三条 ADDED 需求「macOS 侧栏红绿灯悬停视觉反馈」（保持每条文本 <500 字符）。

## Risks

- 近零 alpha 的原生按钮是否在 macOS 实机稳定触发绿钮悬停菜单与点击，需 owner 实机验证；`hitTest` 不检查 alpha，但若系统版本有额外可见性判断，可把 alpha 调到极小正值（保持不可见）或改由 `performClick` 辅助，不得把原生按钮恢复为可见外观。
- 透明命中层位置由 AppKit 异步复贴，极短时间内可能与滑动中的圆点有偏差；因不可见且悬停菜单需要停留时间，实际应无感。若出现命中错位，优先在 `DesktopSidebarHeader` 的 reveal 动画值变化时驱动 overlay 中心（但不得让可见圆点跟随原生）。
- 原生按钮被透明层覆盖后 Flutter 圆点的 `onTap` 兜底不再收到鼠标点击（正常由 AppKit 处理）；测试与可访问性仍依赖 Semantics 与兜底回调。
- E-20 白名单与 E-20 例外必须保持一致，避免设计门禁过期失败。
