# Delivery — macos-sidebar-flat-traffic-lights

> **⚠️ 本文件 §1–§6（2026-12-27 首轮，卡 C）已被 2026-12-28 owner 反馈修订取代**：
> 首轮结论中的「圆点带普通 `Tooltip` 气泡」「原生侧边形态全程隐藏、删除全部原生定位」「`DesktopTrafficLights` 只剩 `setTrafficLightsVisible` 显隐通道」均已作废。
> 当前权威交付说明见文末 **§7「2026-12-28 修订（原生悬停菜单 + 原子状态通道）」**（卡 D / D2 / E / E2 / F）。
> §1–§6 原文保留作为历史记录，未回填、未删改。

---

# Delivery（历史）— macos-sidebar-flat-traffic-lights（卡 C 收口）

> 日期：2026-12-27　执行者：卡 C executor（收口验证）
> 范围：仅验证与文档收口。**未 commit / 未 push / 未 archive**；未改 `proposal.md`、`design.md`、`specs/` 正文与 `openspec/specs/` 正式 spec；未动 `pubspec.lock`；未清理既有未跟踪 `macos/**/swiftpm/` 目录。
> 环境：fvm Flutter 3.47.7（Dart 3.13.5），macOS 主机；跑前 `export https_proxy/http_proxy=http://127.0.0.1:7897 no_proxy=127.0.0.1,localhost`。

## 1. 改动文件清单

tracked（`git status --short`，共 14 个，`git diff --stat`：834 插入 / 730 删除）：

| 文件 | 改动要点 |
|---|---|
| `lib/design_system/tokens.dart` | 新增 `AppSizes.trafficLightSpacing = 8`；保留 `trafficLightSize = 12`、`trafficLightLeadingInset = 12`；删除 `macTrafficLightsWidth`；同步 `bookshelfWidth` 注释 |
| `lib/components/desktop_top_bar.dart` | 新增 `DesktopSidebarTrafficLights`（三枚纯色圆点 `#FF5F57/#FEBC2E/#28C840`、直径 12、间隙 8、组宽 52、无渐变/描边/阴影、悬停不改色；每枚带 `Semantics(button, label)` + `Tooltip`；key `sidebar-traffic-light-{close,minimize,zoom}`；动作 `windowManager.close()/minimize()/maximize()⇄unmaximize()`）；`DesktopSidebarHeader` 恢复 StatelessWidget，macOS 分支 = `Padding(left:12)` + 圆点组 + `AppSpacing.lg`（导航控件起点面板内 80），移除 `sidebar-traffic-lights-slot` / `_holders` / `nativeTrafficLights*` |
| `lib/components/desktop_traffic_lights.dart` | 删除 `centerMethod` / `alignCenter` / `_lastCenter` / `_centerSent` / `TrafficLightsCenterAligner` / 闲置 `shared`；仅保留 `sync(bool)` + `method='setTrafficLightsVisible'` |
| `lib/components/bookshelf_workspace.dart` | `_trafficLightsVisible => chrome?.sideTabBar != true`（侧边形态全程隐藏原生灯）；保留 `_syncTrafficLights()` 去重与 dispose `sync(true)`；更新 `_sidebarPanel` 注释 |
| `lib/components/window_frame.dart` | 顶部形态原生灯留白由 `AppSizes.macTrafficLightsWidth` 改为字面量 `68`（+ 注释说明仅顶部形态） |
| `macos/Runner/AppDelegate.swift` | 删除 `setTrafficLightsCenter` 分支、`trafficLightsTarget`、`trafficLightsDefaultCenters/Frames`、坐标转换与 `capture/restore/apply/placeTrafficLight`；观察者改由 `setTrafficLightsVisible` 安装、仅 async 合并复贴**隐藏态**、不再改任何按钮 frame；`willTerminate` 清理（+19 / -227） |
| `assets/translation.json` | zh_CN「最小化」「缩放」、zh_TW「最小化」「縮放」（`Close` 已存在） |
| `design-spec.md` | 升 v0.14：§4 侧栏头部条款改写为自绘扁平红绿灯；§8 新增 E-20；移除 `macTrafficLightsWidth` 登记行；§7.1 顶栏留白注明仅顶部形态 |
| `test/design/design_consistency_rules.dart` | `hardcoded_color_literal` 新增 `lib/components/desktop_top_bar.dart` `maxMatches: 3`（E-20）白名单 + 文件头注释升至 v0.14 |
| `test/app_shell/desktop_top_bar_test.dart` | 自绘圆点几何/颜色/中心坐标/导航起点、Tooltip 与动作、Linux 不渲染、同帧交接零原生调用 |
| `test/app_shell/workspace_side_platform_header_test.dart` | 侧栏头部平台分支（macOS 圆点 / Linux 无灯位） |
| `test/app_shell/workspace_traffic_lights_test.dart` | 原生显隐单通道：侧边形态全程 `setTrafficLightsVisible(false)`、顶部 `true`、dispose 恢复；无 center 调用 |
| `test/app_shell/workspace_floating_nav_test.dart` | 折叠胶囊/悬浮导航与头部交接（无原生 slot / 无 center） |
| `test/components/desktop_traffic_lights_test.dart` | 桥只剩显隐通道：去重、非 macOS 静默、失败静默 |

未跟踪（本 change 产物 / 既有）：
- `openspec/changes/macos-sidebar-flat-traffic-lights/`（proposal / design / specs / tasks / 本 delivery）
- `macos/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/`、`macos/Runner.xcworkspace/xcshareddata/swiftpm/`（**既有未跟踪，按约束未清理**）

## 2. 验收点 → 验证方式

| 验收点（proposal / spec delta） | 验证方式 | 结果 |
|---|---|---|
| macOS 侧栏头部三枚自绘扁平圆点：颜色 `#FF5F57/#FEBC2E/#28C840`、直径 12、间隙 8、组宽 52、纯色无渐变/描边/阴影、悬停不改色 | `test/app_shell/desktop_top_bar_test.dart`（几何/颜色/悬停断言）+ `test/design` 硬编码颜色门禁（E-20 白名单 3 处）+ `dart format`/`analyze` | ✅ |
| 圆点距面板上/左各 12、与导航控件同垂直中心、窗口内容中心 `(26,26)/(46,26)/(66,26)`、导航控件面板内 80 起 | 同上（坐标与起点断言） | ✅ |
| 圆点在头部 widget 树内、随面板滑入/滑出同帧移动，无异步定位 | 代码结构（`DesktopSidebarHeader` Stateless、无生命周期通道）+ 交接测试「零原生 center/visibility 调用」 | ✅（结构保证；**观感待 owner 实机**） |
| 每枚圆点可点击：close 走关闭守卫、minimize、zoom 按 `isMaximized()` 切换；带 `Semantics(button,label)` 与本地化 `Tooltip`（Close/Minimize/Zoom）；不触发拖窗 | `desktop_top_bar_test.dart` 点击/悬停/Semantics/拖拽不冒泡断言；`assets/translation.json` zh_CN/zh_TW 词条核对（JSON 解析） | ✅ |
| 原生红绿灯在侧边形态全程隐藏（展开/悬停预览/折叠胶囊/沉浸），切顶部恢复；`DesktopTrafficLights` 只剩显隐通道 | `workspace_traffic_lights_test.dart`、`workspace_floating_nav_test.dart`、`components/desktop_traffic_lights_test.dart`；全仓 grep 五关键字零残留 | ✅ |
| 原生侧不再位移/定位：`AppDelegate.swift` 无 center 分支与 frame 改写，观察者仅复贴隐藏态 | 读屏审阅 diff + `xcrun swiftc -parse macos/Runner/AppDelegate.swift` exit 0 + grep `lib/ macos/ test/` 零匹配 | ✅（**全屏往返隐藏待 owner 实机**） |
| Linux 侧边形态不渲染圆点、不留灯位；顶部形态保持原生 | `desktop_top_bar_test.dart`（`TargetPlatform.linux` 变体） | ✅ |
| 契约同步：design-spec v0.14 §4/§8 E-20、spec delta（desktop-shell REMOVED+ADDED、vertical-tabs MODIFIED） | `openspec validate macos-sidebar-flat-traffic-lights --strict` | ✅ valid |
| 门禁：analyze 0、format 0 changed、`pubspec.lock` 零差异、`git diff --check` 干净 | 见 §3 | ✅ |

## 3. 命令与计数

```
fvm flutter analyze --no-pub --fatal-infos --fatal-warnings
  → No issues found! (exit 0)

fvm dart format --output=none --set-exit-if-changed <11 个改动 Dart 文件>
  → Formatted 11 files (0 changed)

tool/test.sh test/design
  → 37 passed / 0 failed / 0 skipped (exit 0)

tool/test.sh test/app_shell/desktop_top_bar_test.dart \
  test/app_shell/workspace_side_platform_header_test.dart \
  test/app_shell/workspace_traffic_lights_test.dart \
  test/app_shell/workspace_floating_nav_test.dart \
  test/components/desktop_traffic_lights_test.dart \
  test/app_shell/workspace_vertical_sidebar_test.dart
  → 48 passed / 0 failed / 0 skipped (exit 0)

tool/test.sh test/app_shell test/components
  → 本 change：+577 ~10 -29　｜　HEAD 基线：+576 ~10 -29（29 个失败测试名集合完全一致）

tool/test.sh test/foundation test/native test/routing test/tool
  → 本 change：+802 ~82 -10　｜　HEAD 基线：+802 ~82 -10（10 个失败名集合完全一致）

fvm flutter test --no-pub --timeout 120s test/features
  → 至 43:28：+3821 ~309 -83（随后卡在基线挂起文件 source_editor_ownership_test.dart）

openspec validate macos-sidebar-flat-traffic-lights --strict   → Change is valid
git diff --check                                                → 干净（exit 0）
git diff -- pubspec.lock                                        → 零差异
grep -rn "setTrafficLightsCenter|alignCenter|centerMethod|macTrafficLightsWidth|sidebar-traffic-lights-slot" lib macos test
                                                                → 零匹配（exit 1）
xcrun swiftc -parse macos/Runner/AppDelegate.swift              → exit 0
```

### 全量 `tool/test.sh` 未能跑完（基线既有阻塞，非本 change 引入）

- `tool/test.sh` 启动即告警 `build/linux/x64/debug/bundle/lib is missing`（macOS 主机无法产出 Linux `flutter_qjs` 插件），js native 类测试必然失败。
- 两次全量尝试：第一次跑到 **86:33（+4269 ~369 -114）**、第二次跑到 **44:21（+4269 ~369 -102）**，都卡在 `test/features/comic_source/source_editor_ownership_test.dart`（单测 10 分钟超时 + `Reentrant call to runAsync() denied`）。该文件在 **HEAD（`8c35eed`）基线 worktree 中同样卡死并报同类错误**，因此判定为基线既有环境阻塞。
- 覆盖改由「分目录运行 + HEAD 基线逐项对照」补齐（见上表与 §4）。

## 4. 失败项与基线判定（不得静默忽略）

| 失败文件（本次运行观察到） | 本 change | HEAD 基线 | 判定 |
|---|---|---|---|
| `test/network/image_config_ownership_test.dart` | 19 | 19 | 基线既有 |
| `test/features/sync/data_sync_content_integration_test.dart` | 18 | 18 | 基线既有 |
| `test/features/sync/app_data_import_journal_test.dart` | 12 | 12 | 基线既有 |
| `test/features/sync/app_data_import_crash_test.dart` | 10 | 10 | 基线既有 |
| `test/features/sync/app_data_import_result_test.dart` | 9 | 8（基线运行被中断） | 基线既有（同类） |
| `test/features/comic_source/source_update_ownership_test.dart` | 9 | 9 | 基线既有 |
| `test/features/comic_source/source_setting_callback_ownership_test.dart` | 9 | 8（基线运行被中断） | 基线既有（同类） |
| `test/features/comic_source/source_editor_ownership_test.dart` | 9（+挂起） | 同样挂起/超时 | 基线既有 |
| `test/features/sync/favorites_import_test.dart` | 3 | 3 | 基线既有 |
| `test/features/sync/data_sync_content_test.dart` | 3 | 3 | 基线既有 |
| `test/features/favorites/favorite_metadata_source_test.dart` | 3 | 3 | 基线既有 |
| `test/features/sync/data_sync_upload_integration_test.dart` | 2 | 2 | 基线既有 |
| `test/features/sync/app_data_import_journal_failure_test.dart` | 2 | 2 | 基线既有 |
| `test/features/sync/data_sync_{transfer,snapshot,archive}_test.dart` | 各 1 | 各 1 | 基线既有 |
| `test/features/reader/chapter_search_test.dart` | 1 | 1 | 基线既有 |
| `test/features/local_comics/import_export/import_presentation_test.dart` | 1 | 1 | 基线既有 |
| `test/app_shell/*`（`keyboard_shortcuts_test` 6、`workspace_close_policy_test` 2、`workspace_reader_tabs_test` 1、`workspace_keyboard_test` 1、`workspace_empty_test` 1、`bookshelf_workspace_test` 1） | 12 | 12（同名集合一致） | 基线既有 |
| `test/components/js_input_native_ownership_test.dart` | 10 | 10 | 基线既有 |
| `test/components/js_ui_callback_native_test.dart` | 7 | 7 | 基线既有 |
| `test/foundation/js_callback_completion_test.dart` | 8 | 8 | 基线既有 |
| `test/foundation/js_immediate_callback_test.dart` | 2 | 2 | 基线既有 |

结论：观察到的失败全部为 **HEAD 基线既有**（js native 所有权 / 真实 App 集成 / 同步归档 / 网络镜像所有权类），**无一涉及本 change 改动的 `lib/components/*`、`lib/design_system/tokens.dart`、`macos/Runner/AppDelegate.swift` 或本 change 更新的测试文件**；本 change 相关 6 个测试文件与设计门禁全绿。基线对照使用临时 worktree `/tmp/venera-baseline`（HEAD `8c35eed`），验证后已删除。

## 5. macOS 实机待 owner 验证项（本 change 无法自动化）

1. **自绘圆点位置**：侧边标签栏形态展开时，三枚圆点是否确实距面板上/左各 12、与导航控件同一水平中心线、导航控件起点面板内 80（视觉上与旧原生定位一致）。
2. **悬停提示**：指针移到三枚圆点是否显示本地化 Tooltip（关闭/最小化/缩放，zh_CN 与 zh_TW），圆点悬停不变色，Tooltip 沿用主题 `tooltipTheme`（深色不白底）。
3. **折叠/展开无位移**：侧栏折叠 ⇄ 展开、悬停预览进出时，圆点是否随面板同帧滑动，**不再出现「先出现在默认/错误位置再跳到目标」的异步位移**（本 change 的核心动机）。
4. **全屏往返隐藏**：进入/退出全屏、最小化还原、跨屏移动、窗口 resize 后，原生标准按钮是否仍保持隐藏（观察者仅复贴隐藏态），不出现原生灯与自绘圆点同时可见。
5. **顶部形态恢复原生**：把标签栏位置切回「顶部」后，独立顶栏与原生红绿灯是否恢复默认位置与可见性；点击/拖拽行为与之前一致。
6. **动作与拖窗**：点击圆点分别执行关闭（走关闭守卫）/最小化/缩放切换；圆点以外的侧栏头部空白仍可拖动窗口，点击圆点不触发拖窗、不误触导航控件。
7. **已知取舍确认**：自绘圆点不再提供原生绿钮的 Move & Resize / Fill & Arrange / 进入全屏悬停菜单（design D-Risks 已记录）。

## 6. 已知风险 / 遗留

- **原生悬停菜单丧失**（已知取舍，owner 明确要求手绘扁平样式优先）。
- **命中区较小**：圆点点击区即 12px 本体（`GestureDetector` + `HitTestBehavior.opaque`）；如需更大命中区，后续可在不改变外观的前提下加透明 padding。
- **原生侧仅保留隐藏态复贴**：若 AppKit 在某些未覆盖通知下重新显示标准按钮，可能出现原生灯与自绘圆点并存；需 owner 实机第 4 项确认。
- **本机全量测试不可完成**：`flutter_qjs` Linux 插件缺失 + `source_editor_ownership_test.dart` 基线挂起；全量门禁建议在 Linux/CI 环境补跑（历史基线：全量 5791/0/150）。
- **未提交**：本 change 全部改动仍在工作树，未 commit / push / archive，按 orchestrator 与 owner 指令处理。

---

# 7. 2026-12-28 修订（原生悬停菜单 + 原子状态通道）

> 执行者：卡 D / D2 / E / E2 / F executor（卡 F = 最终验证与交付，tasks 4.5）
> 范围：仅验证与文档收口。**未 commit / 未 push / 未 archive**；未改 `proposal.md`、`design.md`、`specs/` 正文与 `openspec/specs/` 正式 spec；未动 `pubspec.lock`；未清理既有未跟踪 `macos/**/swiftpm/` 目录；未改任何实现代码（只读复核，发现的观察项记录在 §7.7）。
> 环境：fvm Flutter 3.47.7，macOS 主机；跑前 `export https_proxy/http_proxy=http://127.0.0.1:7897 no_proxy=127.0.0.1,localhost`。

## 7.1 修订起因与双层模型

owner 2026-12-28 反馈：指针移到红绿灯上的期待是**原生窗口管理悬停菜单**（绿钮的 Move & Resize / Fill & Arrange / Full Screen / Move to …），而不是首轮（卡 A）交付的普通 `Tooltip` 气泡「缩放」。因此首轮「删除全部原生定位 / 原生侧边形态全程隐藏」的结论作废，改为**双层模型**（design D1/D2）：

| 层 | 实现 | 职责 |
|---|---|---|
| 可见层 | Flutter 自绘 `DesktopSidebarTrafficLights`（三枚纯色扁平圆点 `#FF5F57` / `#FEBC2E` / `#28C840`，直径 12、间隙 8、组宽 52，无渐变/描边/阴影、悬停不改色、**无 `Tooltip`**） | 侧边标签栏形态下**唯一**可见的红绿灯外观；位于侧栏头部 widget 树内，随面板滑入/滑出**同帧**移动，首帧即定位 |
| 交互层 | 原生 `NSWindow.standardWindowButton(.closeButton/.miniaturizeButton/.zoomButton)`，保持 `isHidden=false`、`isEnabled` 不变，`alphaValue = 0.001`（肉眼不可见）并按 `bounds` 中心叠放到三枚圆点精确中心 `(26,26)/(46,26)/(66,26)` | 提供 AppKit 原生绿钮悬停窗口管理菜单与原生红/黄/绿点击窗口动作；`NSView.hitTest` 不检查 `alphaValue`，近零 alpha 仍可命中 |

形态矩阵：

| 形态 | 原生 `visible` | 原生 `centers` | 结果 |
|---|---|---|---|
| 侧边形态 · 展开 / 紧凑覆盖 / 悬停预览（`_sidebarSurfaceVisible == true`） | `true` | 3 个中心 | 原生按钮作近零 alpha 命中层叠在自绘圆点上 |
| 侧边形态 · 折叠胶囊 / 沉浸阅读 | `false` | `null` | 原生按钮 `isHidden=true`，恢复默认 frame、`alpha=1`，不显示任何红绿灯 |
| 顶部标签栏形态 | `true` | `null` | 原生按钮恢复默认 frame + `alpha=1` 可见外观（与现状一致） |
| dispose | `true` | `null` | 卸载后不遗留隐藏态或陈旧透明叠放 |

## 7.2 原子状态通道（design D3，卡 D2 + 卡 E2）

首版修订（卡 D/E）使用 `setTrafficLightsVisible` + `setTrafficLightsOverlay` **两个**通道；owner 关注的「展开时原生按钮单帧可见闪烁」风险来自两次调用之间的中间帧（`visible=true` 已生效而 alpha/叠放尚未生效 → 原生按钮以 alpha=1、默认 frame 露出）。因此 4.6 / 4.7 把双通道收敛为**单一原子通道**：

- Dart：`DesktopTrafficLights.method = 'setTrafficLightsState'`，唯一入口 `applyState({required bool visible, List<Offset>? centers})`
  - 载荷：`{'visible': bool, 'centers': null | [{'x': double, 'y': double} × 3]}`（close / minimize / zoom 顺序的窗口内容坐标中心）。
  - macOS 限定；`centers` 非空必须恰好 3 个，否则**不调用**且不改动去重状态；按 `(visible, centers 值)` 快照去重（`listEquals`，首次必发）；同步/异步失败静默。
  - 旧 `overlayMethod` / `alignOverlay` / `sync` 已删除（连同旧测试注入签名）。
- 工作区：`BookshelfWorkspace._trafficLightsVisible => chrome?.sideTabBar != true || _sidebarSurfaceVisible`；`_trafficLightsOverlay => chrome?.sideTabBar == true && _sidebarSurfaceVisible ? DesktopSidebarHeader.trafficLightCenters : null`；`_syncTrafficLights()` **只调用一次** `applyState(visible: …, centers: …)`；dispose 单次 `applyState(visible: true, centers: null)`。
- AppKit：唯一 `case "setTrafficLightsState"`，参数必须为含 `visible`（bool，兼容 `NSNumber`）与 `centers`（`NSNull`/nil 或恰好 3 个 `{x,y}`）的 map，缺键/类型错/数量非 3 一律 `FlutterError(code: "INVALID_ARGUMENTS")`；`DispatchQueue.main.async` 后取 `mainFlutterWindow` 调用 `setTrafficLightsState(visible:centers:window:)`。
  - 该 setter 在**一次调用内**原子完成：进入 overlay（原空→新非空）且无基线时 `captureTrafficLightsDefaultFrames`；离开 overlay（原非空→新空）时 `restoreTrafficLightsDefaultFrames` 并清空基线（下次可重新 capture）；写入 `trafficLightsVisible` / `trafficLightsOverlayCenters`；`installTrafficLightsObservers`；最后**一次** `applyTrafficLightsState(window:)` 同时设置 `isHidden = !visible`、`alphaValue = overlayActive ? 0.001 : 1` 与逐按钮中心叠放（偏差 ≥0.01pt 才写 frame）。不产生「已可见但 alpha 仍为 1 / 尚未叠放」的中间态。
  - 观察者保留 `didResize / didUpdate / didBecomeKey / didBecomeMain / didChangeScreen / didDeminiaturize / didEnterFullScreen / didExitFullScreen`，`scheduleTrafficLightsReapply` 条件 `(!centers.isEmpty || !visible)`，合并后只调 `applyTrafficLightsState`；`willTerminate` 清理。
  - 全屏时标准按钮被 AppKit 移入独立 `NSToolbarFullScreenWindow`，定位换算统一经屏幕坐标（`screenPoint` → `buttonWindow.convertPoint(fromScreen:)` → `superview.convert(_:from: nil)`）。

## 7.3 本轮改动文件清单（相对 HEAD `8c35eed`）

tracked 共 14 个文件，`git diff --stat` = **1213 插入 / 715 删除**（含首轮卡 A/B 改动）：

| 文件 | 本轮（2026-12-28）改动要点 |
|---|---|
| `lib/components/desktop_traffic_lights.dart` | 桥收敛为单一 `method='setTrafficLightsState'` + `applyState({visible, centers})` + `TrafficLightsStateSetter(Map<String, Object?>)`；删除 `overlayMethod` / `alignOverlay` / `sync` / 旧 setter；长度校验、按值快照去重（首次必发）、失败静默 |
| `lib/components/desktop_top_bar.dart` | `_TrafficLightDot` 去掉 `Tooltip` 包裹，仅保留 `Semantics(button, label)` + `GestureDetector(opaque)` + 纯色圆点；`DesktopSidebarHeader.trafficLightCenters` 作为唯一几何来源（`(26,26)/(46,26)/(66,26)`，由 `AppSpacing.sm + trafficLightLeadingInset + trafficLightSize/2` 与 `trafficLightSize + trafficLightSpacing` 推导）；`macOSNavControlsLeading = 80`；头部保持 Stateless，圆点组以外空白维持 `DragToMoveArea` |
| `lib/components/bookshelf_workspace.dart` | `_trafficLightsVisible` / `_trafficLightsOverlay` 双公式；`_syncTrafficLights()` 单次 `applyState`；dispose 单次 `applyState(visible: true, centers: null)` |
| `macos/Runner/AppDelegate.swift` | 删除 `setTrafficLightsVisible` / `setTrafficLightsOverlay` 两个 channel case 与旧 Swift setter，改为唯一 `setTrafficLightsState`（map 校验 + 原子 setter + 单次 `applyTrafficLightsState`）；恢复默认 frames 记录/恢复、屏幕坐标换算与逐按钮中心摆放；`alphaValue = overlayActive ? 0.001 : 1`；观察者与 `willTerminate` 清理保持 |
| `design-spec.md` | 升 **v0.15**：§4 第 170 行重写为「自绘可见圆点 + 原生近零 alpha 命中层（原生窗口管理悬停菜单与原生窗口动作）、MUST NOT 包裹普通 `Tooltip`、单一原子通道 `setTrafficLightsState`、仅顶部形态原生可见」；§8 E-20 保持 3 处硬编码平台语义色 |
| `test/design/design_consistency_rules.dart` | `hardcoded_color_literal`（`desktop_top_bar.dart`）`maxMatches: 3` 不变，仅注释/理由同步 v0.15 |
| `test/app_shell/desktop_top_bar_test.dart` | 断言圆点无 `Tooltip` 包裹、悬停 1s 不出现 `Close` 气泡且不改色；保留 `Semantics`、close/minimize/zoom（`isMaximized` 双向）兜底与拖拽不冒泡；几何/颜色/中心坐标/导航起点 80 |
| `test/app_shell/workspace_side_platform_header_test.dart` | 侧栏头部平台分支（macOS 圆点 / Linux 无灯位）+ 原子通道断言 |
| `test/app_shell/workspace_traffic_lights_test.dart` | 展开 / 紧凑覆盖 / 预览 → 单次 `{visible:true, centers:[{26,26},{46,26},{66,26}]}`；折叠胶囊 / 沉浸 → `{visible:false, centers:null}`；顶部 → `{visible:true, centers:null}`；dispose → `{visible:true, centers:null}`；断言 method 集合恒等于 `{setTrafficLightsState}`（机制上不存在分开的两次调用） |
| `test/app_shell/workspace_floating_nav_test.dart` | 折叠胶囊与悬浮导航交接：通道录制 `{visible:false, centers:null}`，无原生 slot / 无旧通道 |
| `test/components/desktop_traffic_lights_test.dart` | `applyState` 载荷（3 个 `{x,y}` / `null`）、首次必发、按值快照去重（同 centers 异 visible、同 visible 异 centers）、非法长度不改去重状态、非 macOS 零调用、默认通道只发 `setTrafficLightsState`、同步与异步抛错静默 |
| `lib/design_system/tokens.dart`、`lib/components/window_frame.dart`、`assets/translation.json` | 首轮卡 A 改动保持（本轮未再变更）：`trafficLightSpacing=8`、删除 `macTrafficLightsWidth`、顶部形态 68 留白字面量、zh_CN/zh_TW `Minimize` / `Zoom` 词条 |

未跟踪（**按约束未清理**）：`macos/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/`、`macos/Runner.xcworkspace/xcshareddata/swiftpm/`；本 change 目录 `openspec/changes/macos-sidebar-flat-traffic-lights/`（proposal / design / specs×2 / tasks / delivery）。

## 7.4 验收点 → 验证方式

| 验收点 | 验证方式 | 结果 |
|---|---|---|
| 侧栏头部三枚自绘扁平圆点：三色、直径 12、间隙 8、组宽 52、纯色无渐变/描边/阴影、悬停不改色 | `test/app_shell/desktop_top_bar_test.dart` + `test/design` 硬编码颜色门禁（E-20 白名单 3 处） | ✅ |
| 圆点距面板上/左各 12、与导航控件同垂直中心、窗口内容中心 `(26,26)/(46,26)/(66,26)`、导航控件面板内 80 起 | `desktop_top_bar_test.dart` / `workspace_side_platform_header_test.dart` 坐标与起点断言 | ✅ |
| 圆点位于头部 widget 树内、随面板同帧滑动、无可见异步位移 | 结构保证（`DesktopSidebarHeader` Stateless、无生命周期通道）+ 交接测试零旧通道调用；**观感待 owner 实机** | ✅（结构） |
| 圆点 **无** 普通 `Tooltip` 气泡；保留 `Semantics(button,label)` 与 Flutter 点击兜底（close/minimize/zoom 双向）；点击不触发拖窗 | `desktop_top_bar_test.dart`（`find.byType(Tooltip)` 内无圆点、悬停 1s 无 `Close` 气泡、点击/拖拽断言）+ `grep "Tooltip("` 在 `desktop_top_bar.dart` 零匹配（仅第 275 行注释提到） | ✅ |
| 侧栏表面可见时原生按钮作近零 alpha 命中层叠放在三枚圆点中心；折叠/沉浸隐藏并清 overlay；顶部恢复原生默认 | `workspace_traffic_lights_test.dart` / `workspace_floating_nav_test.dart`（单次原子载荷断言）+ `AppDelegate.swift` 读屏复核（`alphaValue = overlayActive ? 0.001 : 1`、逐按钮中心摆放、capture/restore 默认 frames） | ✅（**原生菜单与点击待 owner 实机**） |
| 显隐与叠放为**单一原子通道**，不存在分开的两次调用、无中间可见帧 | `desktop_traffic_lights_test.dart`（载荷/去重/非法长度/静默）+ 工作区测试断言 method 集合恒等于 `{setTrafficLightsState}`；全仓 grep 旧双通道零残留 | ✅ |
| 展开 / 预览**无单帧可见原生闪烁** | 由「一次调用内同时写 visible + centers 并只 apply 一次」的结构保证；**无自动化手段证明像素级无闪烁，待 owner 实机** | ⚠️ 待实机 |
| Linux 侧边形态不渲染圆点、不留灯位；顶部形态保持原生 | `desktop_top_bar_test.dart`（`TargetPlatform.linux` 变体） | ✅ |
| 契约同步：`design-spec.md` v0.15 §4 / §8 E-20；spec delta（`design-system/desktop-shell`、`workspace/vertical-tabs`） | `openspec validate macos-sidebar-flat-traffic-lights --strict` | ✅ valid |
| 门禁：analyze 0、format 0 changed、`pubspec.lock` 零差异、`git diff --check` 干净、`swiftc -parse` exit 0 | 见 §7.5 | ✅ |

## 7.5 命令与计数（卡 F，2026-12-28）

```
fvm flutter analyze --no-pub --fatal-infos --fatal-warnings
  → No issues found! (ran in 7.0s, exit 0)

fvm dart format --output=none --set-exit-if-changed <11 个改动 Dart 文件>
  → Formatted 11 files (0 changed) in 0.09 seconds (exit 0)

tool/test.sh test/design
  → 00:02 +37: All tests passed!  → 37 passed / 0 failed / 0 skipped (exit 0)

tool/test.sh test/app_shell/desktop_top_bar_test.dart \
  test/app_shell/workspace_side_platform_header_test.dart \
  test/app_shell/workspace_traffic_lights_test.dart \
  test/app_shell/workspace_floating_nav_test.dart \
  test/components/desktop_traffic_lights_test.dart \
  test/app_shell/workspace_vertical_sidebar_test.dart
  → 00:11 +51: All tests passed!  → 51 passed / 0 failed / 0 skipped (exit 0)

tool/test.sh test/app_shell test/components
  → 02:50 +580 ~10 -29: Some tests failed (exit 1)
  → 29 个失败测试名集合与卡 C 记录的 HEAD(8c35eed) 基线集合完全一致（见 §7.6）

openspec validate macos-sidebar-flat-traffic-lights --strict   → Change 'macos-sidebar-flat-traffic-lights' is valid (exit 0)
git diff --check                                                → 干净（exit 0）
git diff --stat -- pubspec.lock                                 → 零差异（空输出）
xcrun swiftc -parse macos/Runner/AppDelegate.swift              → exit 0

grep -rn "setTrafficLightsCenter|alignCenter|centerMethod|macTrafficLightsWidth|sidebar-traffic-lights-slot" lib macos test
                                                                → 零匹配（exit 1）
grep -rn "setTrafficLightsVisible|setTrafficLightsOverlay|overlayMethod|alignOverlay" lib macos test
                                                                → 零匹配（exit 1）
grep -n "Tooltip(" lib/components/desktop_top_bar.dart          → 零匹配（exit 1；仅第 275 行注释提及 Tooltip）
grep -n "setTrafficLightsState|applyState" lib macos test        → 仅 desktop_traffic_lights.dart / bookshelf_workspace.dart /
                                                                  AppDelegate.swift / 5 个测试文件（无第三处实现）
AppDelegate.swift 关键行                                          → 70 `case "setTrafficLightsState"`；111 调用原子 setter；
                                                                  189 `setTrafficLightsState(visible:centers:window:)`；
                                                                  212 `applyTrafficLightsState(window:)`；221 `alpha = overlayActive ? 0.001 : 1`
```

## 7.6 回归与基线判定（不得静默忽略）

- 本轮只跑 `tool/test.sh test/app_shell test/components`（**+580 ~10 -29**）。全量 `tool/test.sh` 在本机仍不可完成：`build/linux/x64/debug/bundle/lib` 缺失（macOS 主机无法产出 Linux `flutter_qjs` 插件）+ `test/features/comic_source/source_editor_ownership_test.dart` 在 HEAD 基线同样挂起（卡 C 已用临时 worktree 对照确认，属基线既有环境阻塞）。本轮未重跑 `test/foundation test/native test/routing test/tool` 与 `test/features`（卡 C 已在同一 HEAD `8c35eed` 上完成对照：+802 ~82 -10 与基线逐名一致；`test/features` 失败全部为 js native / 真实 App 集成 / 同步归档类基线既有失败）。
- 29 个失败测试名（本轮实测逐条提取）与卡 C 记录的 HEAD `8c35eed` 基线集合**完全一致**：

| 失败文件 | 本轮失败数 | 基线（卡 C，HEAD `8c35eed`） | 判定 |
|---|---|---|---|
| `test/app_shell/keyboard_shortcuts_test.dart` | 6 | 6 | 基线既有 |
| `test/app_shell/workspace_close_policy_test.dart` | 2 | 2 | 基线既有 |
| `test/app_shell/workspace_reader_tabs_test.dart` | 1 | 1 | 基线既有 |
| `test/app_shell/workspace_keyboard_test.dart` | 1 | 1 | 基线既有 |
| `test/app_shell/workspace_empty_test.dart` | 1 | 1 | 基线既有 |
| `test/app_shell/bookshelf_workspace_test.dart` | 1 | 1 | 基线既有 |
| `test/components/js_input_native_ownership_test.dart` | 10 | 10 | 基线既有（`flutter_qjs` Linux 插件缺失） |
| `test/components/js_ui_callback_native_test.dart` | 7 | 7 | 基线既有（同上） |
| **合计** | **29** | **29** | 集合逐名一致，无新增 |

- 通过数 +580 对比卡 C 本 change 运行的 +576：多出的 4 个通过来自卡 D / D2 新增/改写的断言（本 change 相关 6 文件由 48 → 51 passed），失败数与失败名集合不变。
- 结论：**未观察到任何由本 change 引入的新失败**；所有失败均落在 js native 所有权 / 真实 App 集成 / 快捷键与关闭策略等 HEAD 基线既有失败上，无一涉及本 change 改动的 `lib/components/*`、`lib/design_system/tokens.dart`、`macos/Runner/AppDelegate.swift` 或本 change 更新的测试文件。

## 7.7 只读复核观察项（未改实现，供 architect / owner 判读）

1. `macos/Runner/AppDelegate.swift` 通道入口 `guard let arguments = call.arguments as? [String: Any], let rawCenters = arguments["centers"]`：缺少 `centers` 键即返回 `INVALID_ARGUMENTS`。当前 Dart 载荷恒含 `visible` 与 `centers` 两键（Dart `null` 经标准编解码为 `NSNull`，可正常解为 nil），因此**当前无功能缺陷**；若将来有调用方省略 `centers` 键会被判非法，属契约严格性观察项。
2. `captureTrafficLightsDefaultFrames(window:)` 在任一标准按钮取不到时**直接 return 且不记录基线**；此时离开 overlay 时 `restoreTrafficLightsDefaultFrames` 因基线为空而 no-op，原生按钮可能停留在叠放位置。正常窗口三钮必然存在，仅作极端场景（按钮被系统临时移除）风险登记。
3. `scheduleTrafficLightsReapply` 的 async 回合使用 `self.mainFlutterWindow` 而非通知携带的窗口对象；单窗口应用下等价，多窗口场景未覆盖。
4. `installTrafficLightsObservers` 以 `guard trafficLightsObservers.isEmpty` 只安装一次，仅在 `willTerminate` 移除；进程生命周期内不会重复安装，行为符合预期。
5. AppKit 侧（悬停菜单、点击命中、坐标换算、全屏 `NSToolbarFullScreenWindow` 场景）**无自动化测试覆盖**，只能由 owner 实机验证；Dart 侧只能证明「通道载荷与调用次数正确」。

## 7.8 macOS 实机待 owner 验证项（本 change 无法自动化）

1. **绿点悬停原生菜单**：侧边标签栏形态展开时，指针悬停绿色圆点是否弹出 AppKit 原生窗口管理菜单（Move & Resize / Fill & Arrange / Full Screen / Move to …）。
2. **三钮原生点击**：点击红 / 黄 / 绿是否执行原生关闭（走窗口关闭守卫）、最小化、缩放/还原窗口动作。
3. **无普通 Tooltip 气泡**：悬停三枚圆点不再出现「关闭 / 最小化 / 缩放」文字气泡；圆点悬停不变色。
4. **可见圆点首帧准确无位移**：侧栏折叠 ⇄ 展开、悬停预览进出、紧凑覆盖开合时，圆点是否随面板同帧滑动，首帧即在 `(26,26)/(46,26)/(66,26)`，**不再出现「先出现在默认/错误位置再跳到目标」**（本 change 的核心动机）。
5. **展开 / 预览无单帧可见原生闪烁**：原子通道后，展开或预览出现的那一帧不应看到原生标准按钮以可见外观闪出（这是 4.6 / 4.7 收敛双通道的直接目标）。
6. **折叠胶囊 / 沉浸阅读隐藏**：侧栏折叠为胶囊或进入沉浸阅读时，原生按钮应 `isHidden=true` 且 overlay 清空，窗口上不出现任何红绿灯。
7. **全屏往返隐藏**：进入 / 退出全屏、最小化还原、跨屏移动、窗口 resize 后，命中层是否仍与圆点对齐、折叠态是否仍隐藏，不出现原生灯与自绘圆点同时可见。
8. **顶部形态恢复原生默认**：把标签栏位置切回「顶部」后，原生红绿灯是否恢复默认位置与可见外观（`alpha=1`、默认 frame），点击/拖拽行为与之前一致。
9. **圆点以外头部空白仍可拖窗**；点击圆点不触发拖窗、不误触导航控件。
10. **命中层错位观察**：透明命中层由 AppKit 异步复贴，滑动过程中极短时间内可能与圆点有偏差（不可见）；若悬停菜单命中不到圆点，请记录现象（design Risks 已登记）。

## 7.9 已知风险 / 遗留

- **近零 alpha 命中层的系统版本依赖**：`NSView.hitTest` 不检查 `alphaValue`，但若某 macOS 版本对标准窗口按钮有额外可见性判断，原生悬停菜单可能不出现；届时可把 alpha 调到更小正值或改用 `performClick` 辅助，**不得把原生按钮恢复为可见外观**（design Risks）。
- **Flutter `onTap` 兜底被透明层遮蔽**：命中层激活时点击由 AppKit 处理，Flutter 圆点兜底回调收不到鼠标点击；`Semantics` 标签与兜底仍保留用于可访问性与无原生命中层场景。
- **命中层跟随精度**：命中层位置由 AppKit 异步复贴，只影响不可见层；如出现命中错位，优先在 reveal 动画值变化时驱动 overlay 中心，但不得让可见圆点跟随原生。
- **AppKit 侧零自动化覆盖**（见 §7.7 第 5 条）；本轮门禁只覆盖 Dart 通道契约、几何/颜色与设计一致性。
- **本机全量测试仍不可完成**（`flutter_qjs` Linux 插件缺失 + `source_editor_ownership_test.dart` 基线挂起）；全量门禁建议在 Linux/CI 环境补跑。
- **未提交**：本 change 全部改动仍在工作树，未 commit / push / archive，按 orchestrator 与 owner 指令处理。

---

# 8. 2026-12-28 悬停动画修订（卡 D3 / E3 / D4 / F2）

> 执行者：卡 D3 / E3 / D4 实现，卡 F2 = 最终验证与交付（tasks 5.3）
> 范围：仅验证与文档收口。**未 commit / 未 push / 未 archive**；未改 `proposal.md`、`design.md`、`specs/` 正文与 `openspec/specs/` 正式 spec；未动 `pubspec.lock`；未清理既有未跟踪 `macos/**/swiftpm/` 目录；本卡**未改任何实现代码**（只读复核，观察项记录在 §8.7）。
> 环境：fvm Flutter 3.47.7，macOS 主机；跑前 `export https_proxy/http_proxy=http://127.0.0.1:7897 no_proxy=127.0.0.1,localhost`。

## 8.1 修订起因

owner 2026-12-28 二次反馈：原生绿钮窗口管理菜单已出现，但指针移到红绿灯上仍缺少对应**悬停动画**（常见效果：圆点变暗 + 显示关闭 / 最小化 / 最大化图标）。根因：近零 alpha 的原生命中层覆盖在 Flutter 视图之上接收鼠标事件，Flutter 自身 `MouseRegion` 收不到进入/离开，因此悬停状态必须由 AppKit 检测后经通道回传（design D5）。

## 8.2 悬停状态链路（AppKit tracking → `trafficLightsHover` → `DesktopTrafficLights.hovered` → 动画）

```
指针进入/离开透明原生标准按钮
  └─ NSTrackingArea(rect: .zero, [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                    owner: TrafficLightHoverTracker, userInfo: ["index": i])   ← 每钮一个
       └─ TrafficLightHoverTracker.mouseEntered / mouseExited
            维护 enteredIndices: Set<Int>；空→非空 = true；非空→空 = false
            （三钮间直接移动不闪断）
            └─ AppDelegate.setTrafficLightsHover(_:)（trafficLightsHoverSent 去重）
                 └─ methodChannel.invokeMethod("trafficLightsHover", arguments: Bool)
                      └─ Dart DesktopTrafficLights.hoverEvent = 'trafficLightsHover'
                         （ensureHoverHandler() 在共享 channel 注册，幂等；非 bool 忽略；
                           其它方法抛 MissingPluginException）
                         └─ DesktopTrafficLights.hovered (ValueNotifier<bool>)
                              └─ DesktopSidebarTrafficLights 的 ValueListenableBuilder<bool>
                                   └─ _TrafficLightDot：
                                        · 填充色 AnimatedContainer(AppMotion.fast, easeOut)
                                          base → Color.lerp(base, scheme.scrim, 0.18)
                                        · 图标 AnimatedOpacity(0↔1) + AnimatedScale(0.6↔1)
                                          close(8) / remove(8) / open_in_full(7)，
                                          色 scheme.scrim.withValues(alpha: 0.72)
```

安装/移除规则（`AppDelegate.syncTrafficLightsTracking(window:)`，在 `applyTrafficLightsState` 末尾调用）：

- 仅在 `overlayActive && trafficLightsVisible && window.isKeyWindow` 时安装三个 tracking area；已装满 3 个直接返回（frame 复贴不重装，`.inVisibleRect` 随按钮移动，含全屏 `NSToolbarFullScreenWindow` 场景）；安装不完整则回滚。
- 其余情况（隐藏 / overlay 清空 / 窗口失去 key）调用 `removeTrafficLightsTracking()`：移除自己的 areas、清空 tracker 索引、`setTrafficLightsHover(false)`，幂等。
- 观察者列表新增 `NSWindow.didResignKeyNotification`，失焦时经合并 reapply 走同一路径复位；`willTerminate` 先 `removeTrafficLightsTracking()` 再 teardown。
- 顶部标签栏形态 overlay 为空 → 不装 tracking，原生可见按钮的系统 hover 行为不变。
- Dart 侧复位：`applyState` 在 macOS 下先 `ensureHoverHandler()`，且在 `!visible || centers == null` 时（含去重跳发）把 `hovered` 复位为 false。

## 8.3 本轮改动文件清单（相对 HEAD `8c35eed`；tracked 14 个，`git diff --stat` = 1748 插入 / 709 删除，含前几轮）

| 文件 | 本轮（悬停动画修订）改动要点 |
|---|---|
| `lib/components/desktop_traffic_lights.dart` | 新增 `static const hoverEvent = 'trafficLightsHover'`、`static final ValueNotifier<bool> hovered`、`static void ensureHoverHandler()`（`_hoverHandlerInstalled` 幂等守卫；仅处理 `trafficLightsHover` bool → `hovered.value`，其它方法抛 `MissingPluginException`）；`applyState` 首次 macOS 调用确保 handler 已装，`!visible || centers == null` 时复位 `hovered=false`；原子通道 `setTrafficLightsState` / 载荷 / 去重 / 静默失败不变 |
| `lib/components/desktop_top_bar.dart` | `DesktopSidebarTrafficLights` 保持 Stateless，用 `ValueListenableBuilder<bool>(DesktopTrafficLights.hovered)` 驱动三圆点；`_TrafficLightDot` 填充容器改 `AnimatedContainer(duration: AppMotion.fast, curve: Curves.easeOut, BoxDecoration(color: fill, shape: circle))`（卡 D4 颜色过渡补齐），图标 `AnimatedOpacity` + `AnimatedScale`（`AppMotion.fast`、easeOut、0.6→1）；图标 close 8 / remove 8 / open_in_full 7，色 `scheme.scrim.withValues(alpha: 0.72)`；变暗 `Color.lerp(base, scheme.scrim, 0.18)`；外径 12 / 间距 8 / 中心坐标 / `Semantics` / `onTap` 兜底不变，无 `Tooltip`，文件内 `Color(0x…)` 仍恰 3 处（E-20） |
| `macos/Runner/AppDelegate.swift` | 新增实例属性 `methodChannel`（`applicationDidFinishLaunching` 赋值）、`trafficLightsHoverSent` 去重字段、lazy `trafficLightsHoverTracker`、`trafficLightsTrackingAreas`；新增 `setTrafficLightsHover(_:)`、`syncTrafficLightsTracking(window:)`、`installTrafficLightsTracking(window:)`、`removeTrafficLightsTracking()`；文件末尾新增 `private final class TrafficLightHoverTracker: NSResponder`（`enteredIndices`、`mouseEntered`/`mouseExited`、`clear()`、`[weak self]` 回调）；观察者新增 `didResignKeyNotification`；`willTerminate` 先移除 tracking；`setTrafficLightsState` 原子逻辑与 `applyTrafficLightsState` 的 hidden/alpha/frame 逻辑未破坏 |
| `design-spec.md` | 升 **v0.16**：版本行注明悬停反馈；§4 第 170 行补「悬停视觉反馈」条款（AppKit tracking → `trafficLightsHover` → `hovered`；`applyState` 隐藏/清空 MUST 复位；`Color.lerp(base, scheme.scrim, 0.18)`；`AppMotion.fast` + easeOut；图标 close 8 / remove 8 / open_in_full 7、色 `scrim` α0.72；几何/Semantics/onTap 不变）；§8 E-20 引用同步 v0.16，仍 3 处 |
| `test/design/design_consistency_rules.dart` | `hardcoded_color_literal`（`desktop_top_bar.dart`）`maxMatches: 3` 不变，仅注释/理由同步 v0.16 |
| `test/app_shell/desktop_top_bar_test.dart` | 新增 native→Dart `trafficLightsHover` 事件驱动的悬停用例：变暗色、三图标与尺寸/颜色、半程透明度在 (0,1) 证明 `AppMotion.fast` 过渡、`AnimatedContainer` duration/curve、pump 半程颜色处于 base 与 dark 之间且 settle 后等于 `Color.lerp(base, scrim, 0.18)`、离开恢复、`applyState` 隐藏复位、几何/Semantics/无 Tooltip 不变 |
| `test/components/desktop_traffic_lights_test.dart` | 新增 `ensureHoverHandler` 幂等（重复注册仅回调一次）、`trafficLightsHover` bool 更新、非 bool 忽略、未知方法返回协议空回复（`MissingPluginException` 的标准映射）且不改变 `hovered`、`applyState` 自动装 handler、隐藏/清空/去重态复位 |
| `test/app_shell/workspace_side_platform_header_test.dart`、`workspace_traffic_lights_test.dart`、`workspace_floating_nav_test.dart`、`lib/components/bookshelf_workspace.dart`、`lib/components/window_frame.dart`、`lib/design_system/tokens.dart`、`assets/translation.json` | 本轮未再变更（沿用前几轮状态；工作区仍只调用一次原子 `applyState`） |

未跟踪（**按约束未清理**）：`macos/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/`、`macos/Runner.xcworkspace/xcshareddata/swiftpm/`；本 change 目录 `openspec/changes/macos-sidebar-flat-traffic-lights/`。

## 8.4 验收点 → 验证方式

| 验收点 | 验证方式 | 结果 |
|---|---|---|
| 悬停状态由 AppKit 检测并经 `trafficLightsHover` 回传；Dart 端只处理该事件 | `AppDelegate.swift` 读屏复核（tracking area 安装/移除、`invokeMethod("trafficLightsHover", arguments: hovered)`、去重）+ `desktop_traffic_lights_test.dart`（`ensureHoverHandler` 幂等 / bool / 非 bool / 未知方法） | ✅（**AppKit 实际触发待 owner 实机**） |
| 悬停时整组圆点变暗（`Color.lerp(base, scheme.scrim, 0.18)`）且颜色以 `AppMotion.fast` 过渡（不跳变） | `desktop_top_bar_test.dart`（`AnimatedContainer` duration/curve 断言 + 半程颜色处于两端之间 + settle 等于 lerp 值；离开同理恢复） | ✅ |
| 悬停时中心淡入 × / − / ⤢ 图标（close 8 / remove 8 / open_in_full 7，色 `scrim` α0.72），离开后消失 | `desktop_top_bar_test.dart`（图标存在、尺寸、颜色、半程 opacity ∈ (0,1)、离开后 opacity 0） | ✅ |
| 几何 / `Semantics` / `onTap` 兜底 / 无 `Tooltip` / 无新增硬编码色（E-20 仍 3 处）不变 | 相关 6 测试文件 + `test/design`（37 passed）+ `grep -c "Color(0x"` = 3 | ✅ |
| 隐藏 / 清空 overlay / 去重跳发时 `hovered` 复位 false；折叠胶囊与沉浸阅读不显示图标 | `desktop_traffic_lights_test.dart` + `desktop_top_bar_test.dart`（`applyState` 复位断言） | ✅ |
| 离开 / 隐藏 / 失焦 / 切顶部时 AppKit 移除 tracking 并发 false；顶部形态不装 tracking | `AppDelegate.swift` 读屏复核（`syncTrafficLightsTracking` 条件、`removeTrafficLightsTracking` 幂等、`didResignKeyNotification` 观察者、`willTerminate`） | ✅（**待 owner 实机**） |
| 原子通道 `setTrafficLightsState` 未被悬停修订破坏；旧双通道与旧五关键字零残留 | grep（见 §8.5）+ 相关测试（method 集合恒等于 `{setTrafficLightsState}`）+ `swiftc -parse` exit 0 | ✅ |
| 契约同步：`design-spec.md` v0.16 §4 悬停条款 / §8 E-20 | `openspec validate macos-sidebar-flat-traffic-lights --strict` | ✅ valid |
| 门禁：analyze 0、format 0 changed、`pubspec.lock` 零差异、`git diff --check` 干净 | 见 §8.5 | ✅ |

## 8.5 命令与计数（卡 F2，2026-12-28）

```
fvm flutter analyze --no-pub --fatal-infos --fatal-warnings
  → No issues found! (ran in 8.3s, exit 0)

fvm dart format --output=none --set-exit-if-changed <11 个改动 Dart 文件>
  → Formatted 11 files (0 changed) in 0.18 seconds (exit 0)

tool/test.sh test/design
  → 00:02 +37: All tests passed!  → 37 passed / 0 failed / 0 skipped (exit 0)

tool/test.sh test/app_shell/desktop_top_bar_test.dart \
  test/app_shell/workspace_side_platform_header_test.dart \
  test/app_shell/workspace_traffic_lights_test.dart \
  test/app_shell/workspace_floating_nav_test.dart \
  test/components/desktop_traffic_lights_test.dart \
  test/app_shell/workspace_vertical_sidebar_test.dart
  → 00:16 +55: All tests passed!  → 55 passed / 0 failed / 0 skipped (exit 0)

tool/test.sh test/app_shell test/components
  → 02:41 +584 ~10 -29: Some tests failed (exit 1)
  → 29 个失败测试名集合与卡 C / 卡 F 记录的 HEAD(8c35eed) 基线集合逐名一致（见 §8.6）

openspec validate macos-sidebar-flat-traffic-lights --strict   → Change 'macos-sidebar-flat-traffic-lights' is valid (exit 0)
git diff --check                                                → 干净（exit 0）
git diff --stat -- pubspec.lock                                 → 零差异（空输出）
xcrun swiftc -parse macos/Runner/AppDelegate.swift              → exit 0
git status --short                                              → 14 个 tracked 改动 + 未跟踪 openspec change 目录 + 既有未跟踪 macos/**/swiftpm/（未触碰）

grep -rn "setTrafficLightsCenter|alignCenter|centerMethod|macTrafficLightsWidth|sidebar-traffic-lights-slot" lib macos test
                                                                → 零匹配（exit 1）
grep -rn "setTrafficLightsVisible|setTrafficLightsOverlay|overlayMethod|alignOverlay" lib macos test
                                                                → 零匹配（exit 1）
grep -rn "setTrafficLightsState|applyState" lib macos test       → 仅 desktop_traffic_lights.dart(3) / bookshelf_workspace.dart(2) /
                                                                  AppDelegate.swift(3) / 5 个测试文件（无第三处实现）
grep -rn "trafficLightsHover|hoverEvent|ensureHoverHandler" lib macos test
                                                                → Dart: desktop_traffic_lights.dart（hoverEvent 常量 / ensureHoverHandler / 调用点）
                                                                  AppKit: AppDelegate.swift（去重字段 / invokeMethod("trafficLightsHover")）
                                                                  测试: desktop_traffic_lights_test.dart、desktop_top_bar_test.dart
                                                                  → 两端事件名一致，仅此一个事件
grep -n "AnimatedContainer|AnimatedOpacity|AnimatedScale|Tooltip" lib/components/desktop_top_bar.dart
                                                                → 400 AnimatedContainer（颜色过渡）/ 407 AnimatedOpacity / 411 AnimatedScale；
                                                                  `Tooltip(` 零匹配（仅 276 行注释提及）
grep -c "Color(0x" lib/components/desktop_top_bar.dart          → 3（E-20 不变）
AppDelegate.swift 关键符号                                        → TrafficLightHoverTracker(68/477)、NSTrackingArea(294)、
                                                                  removeTrafficLightsTracking(309)、setTrafficLightsState(95/136/214)、
                                                                  setTrafficLightsHover(266)、syncTrafficLightsTracking(279/285)
```

## 8.6 回归与基线判定（不得静默忽略）

- 本轮跑 `tool/test.sh test/app_shell test/components` → **+584 ~10 -29**。全量 `tool/test.sh` 在本机仍不可完成（`build/linux/x64/debug/bundle/lib` 缺失，macOS 主机无法产出 Linux `flutter_qjs` 插件；`test/features/comic_source/source_editor_ownership_test.dart` 在 HEAD 基线同样挂起）——沿用卡 C 在同一 HEAD `8c35eed` 上完成的分目录基线对照结论（`test/foundation test/native test/routing test/tool` +802 ~82 -10 与基线逐名一致；`test/features` 失败全部为 js native / 真实 App 集成 / 同步归档类基线既有失败）。本轮未重跑这两个目录，边界如实记录。
- 29 个失败测试名（本轮实测逐条提取）与卡 C / 卡 F 记录的 HEAD `8c35eed` 基线集合**完全一致**：

| 失败文件 | 本轮失败数 | 基线（卡 C / 卡 F，HEAD `8c35eed`） | 判定 |
|---|---|---|---|
| `test/app_shell/keyboard_shortcuts_test.dart` | 6 | 6 | 基线既有 |
| `test/app_shell/workspace_close_policy_test.dart` | 2 | 2 | 基线既有 |
| `test/app_shell/workspace_reader_tabs_test.dart` | 1 | 1 | 基线既有 |
| `test/app_shell/workspace_keyboard_test.dart` | 1 | 1 | 基线既有 |
| `test/app_shell/workspace_empty_test.dart` | 1 | 1 | 基线既有 |
| `test/app_shell/bookshelf_workspace_test.dart` | 1 | 1 | 基线既有 |
| `test/components/js_input_native_ownership_test.dart` | 10 | 10 | 基线既有（`flutter_qjs` Linux 插件缺失） |
| `test/components/js_ui_callback_native_test.dart` | 7 | 7 | 基线既有（同上） |
| **合计** | **29** | **29** | 集合逐名一致，**无新增失败** |

- 通过数 +584 对比卡 F 的 +580：多出的 4 个通过来自卡 D3 / D4 新增的悬停断言（本 change 相关 6 文件由 51 → 55 passed）；失败数、失败名集合与跳过数（~10）均不变。
- 结论：**未观察到任何由本 change（含本轮悬停修订）引入的新失败**；所有失败均落在 js native 所有权 / 真实 App 集成 / 快捷键与关闭策略等 HEAD 基线既有失败上，无一涉及本 change 改动的 `lib/components/*`、`lib/design_system/tokens.dart`、`macos/Runner/AppDelegate.swift` 或本 change 更新的测试文件。

## 8.7 只读复核观察项（未改实现，供 architect / owner 判读）

1. **Dart 端共享通道 handler 唯一性已核实**：`venera/method_channel` 在 `lib/` 中被 6 处引用，但只有 `desktop_traffic_lights.dart` 调用 `setMethodCallHandler`（另一处 `lib/features/reader/volume.dart` 用的是独立通道 `venera/volume`），因此悬停 handler 不会被其它组件覆盖；反之若将来有组件在同一通道注册 handler，会覆盖悬停监听（MethodChannel 为单 handler 语义）。
2. **`ensureHoverHandler` 幂等靠静态 `_hoverHandlerInstalled`**：进程内只装一次，测试中经 `handlePlatformMessage` 模拟事件验证「重复注册仅回调一次」；若某测试/运行期需要重装（handler 被外部替换）无自愈路径，当前无此场景。
3. **`syncTrafficLightsTracking` 的「已装满 3 个即返回」**假设三个标准按钮实例在 overlay 周期内不变；若 AppKit 在全屏搬迁等场景替换按钮实例，旧 tracking area 会随旧视图失效而 `trafficLightsTrackingAreas` 计数仍为 3，导致不再重装——`.inVisibleRect` 场景下未观察到问题，仅登记为极端场景风险。
4. **窗口非 key 时不装 tracking**：应用以非 key 状态启动时首次 `applyTrafficLightsState` 不安装 tracking，需等 `didBecomeKeyNotification` 触发合并 reapply 后才安装；正常启动窗口即为 key，观察项仅供核对。
5. **AppKit 侧零自动化覆盖**：`NSTrackingArea` 事件→通道 bool 的行为只能由 `swiftc -parse`（exit 0）+ owner 实机验证；Dart 侧只证明「事件处理、动画与复位正确」。
6. **契约文本内部张力（未改 spec）**：`design-spec.md` §4 第 170 行同段既保留「纯色、无渐变/描边/阴影、悬停不改色」（描述基础外观）又新增「`hovered == true` 时填充色变为 `Color.lerp(base, scheme.scrim, 0.18)`」（描述悬停反馈）；两句话在字面上有张力，实际语义为「非悬停态保持纯色、悬停态按 scrim 变暗」。属文案观察项，本卡未改 spec 正文。
7. 相关 6 测试文件运行中打印过一段 `WorkspaceStore.assignment` / `SettingsSaveState.saveSetting` 的异步栈日志，但该轮 **55 passed / 0 failed / 0 skipped**，属测试内已处理的既有日志噪声，非失败。

## 8.8 macOS 实机待 owner 验证项（本 change 无法自动化）

1. **悬停三圆点变暗 + 图标淡入**：侧边标签栏形态展开时，指针移到红/黄/绿任一圆点，三枚圆点是否**整组**以 160ms easeOut 变暗（`scrim` lerp 0.18），并在中心淡入并缩放显示关闭 ×（8px）、最小化 −（8px）、最大化 ⤢（7px）图标。
2. **离开恢复**：指针移出红绿灯区域后，三色是否平滑恢复为 `#FF5F57` / `#FEBC2E` / `#28C840` 且图标淡出；**在三个圆点之间直接移动时是否保持悬停不闪断**。
3. **悬停时原生行为仍正常**：悬停绿点是否仍弹出 AppKit 原生窗口管理菜单（Move & Resize / Fill & Arrange / Full Screen / Move to …）；三钮点击是否仍执行原生关闭（走窗口关闭守卫）/ 最小化 / 缩放还原。
4. **折叠 / 隐藏 / 失焦 / 顶部形态复位**：侧栏折叠为胶囊、进入沉浸阅读、窗口失去 key、把标签栏切回「顶部」时，tracking 是否移除、悬停态是否复位，且**不残留任何图标或变暗状态**；顶部形态原生红绿灯恢复默认位置与可见外观。
5. **可见圆点首帧无位移 / 展开无单帧原生闪烁**（沿用 §7.8 第 4、5 项，本轮修订不得回归）。
6. **图标可读性与对比**：变暗后 `scrim` α0.72 的图标在浅色与深色主题下是否清晰可辨；若过淡/过浓请记录现象（不新增硬编码色，只能调 scrim 混合比或 alpha）。
7. **全屏往返与跨屏**：进入/退出全屏、最小化还原、跨屏移动、窗口 resize 后，悬停命中层是否仍与圆点对齐，悬停动画是否仍正常触发。

## 8.9 已知风险 / 遗留

- **悬停检测完全依赖 AppKit tracking area**：透明命中层必须处于 `overlayActive && visible && window.isKeyWindow`；任何未覆盖的通知导致 tracking 失效时，悬停动画会不触发（但不影响原生菜单/点击与可见圆点）。若出现「悬停无动画」，优先核对 tracking 安装条件与 `.inVisibleRect` 行为。
- **Dart `onTap` 兜底被透明层遮蔽**（沿用 §7.9）：命中层激活时点击由 AppKit 处理；`Semantics` 与兜底仍保留用于可访问性与无原生命中层场景。
- **本机全量测试仍不可完成**（`flutter_qjs` Linux 插件缺失 + `source_editor_ownership_test.dart` 基线挂起）；全量门禁建议在 Linux/CI 环境补跑。
- **未提交**：本 change 全部改动仍在工作树，未 commit / push / archive，按 orchestrator 与 owner 指令处理。
