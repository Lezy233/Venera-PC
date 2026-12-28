# Design

## Decisions

### D1. 统一 morph 几何与插值

- 端点：
  * 完整面板表面（`_sidebarPanel` 的 DecoratedBox 内框）：`Rect.fromLTWH(AppSpacing.sm, AppSpacing.sm, width - 2*sm, height - 2*sm)`，宽 240（侧栏宽 256），高 窗高−16；圆角 `AppRadius.lg`(12)；底色 `contentSurfaceRaised`。
  * 悬浮胶囊表面：`Rect.fromLTWH(AppSpacing.sm, AppSpacing.sm, floatingNavWidth=168, floatingNavHeight=36)`；圆角胶囊半径（`floatingNavHeight/2=18` 或 `AppRadius.pill` 裁到半高；两端视觉一致）；底色 `contentSurfaceHigh`。
- 共享进度 `t`（0=胶囊，1=完整面板）取自现有 `_sidebarReveal.value`；动画期间 `_morphing` 标记保持 morph 层挂载（从 0→1 或 1→0 整段），完成后切回稳态组件。面板表面用 `AnimatedBuilder` + `ClipPath`/超椭圆路径（复用 `appSuperellipsePath` 或 `appClipRRect` 动态半径）实现；颜色/阴影按 `Color.lerp`/`AppShadows.floating` 插值；不重建 `widget.child`。
- 侧栏完整内容（导航树/标签列表等）随面板 clip 裁切，opacity 在折叠前 35% 内快速淡出（展开最后 35% 淡入），`IgnorePointer`+`ExcludeSemantics` 避免过渡中误触/读屏重复。
- 过渡期间只渲染一份 `DesktopWorkspaceNavControls`（morph overlay）：相对表面 x 从 80 插值到 4（窗口 x≈88→12），y 中心固定 26（展开头部行与胶囊同高 36，顶部同 sm 边距）；展开头部原按钮在 morph 期间隐藏（Opacity/Offstage + ExcludeSemantics），不出现双份按钮/双焦点。终点几何与稳态侧栏头部/`DesktopFloatingNavCluster` 完全一致，handoff 无跳帧。
- 动画中点击 toggle/胶囊侧栏开关或 Esc 关闭：直接对 `_sidebarReveal` 反向 `animateTo` 当前值到新目标，由同一 controller 重定向，不重新创建 morph 层。

### D2. 页面避让与内容偏移联动

- 固定侧栏内容偏移继续 `left: width * reveal`；紧凑覆盖层内容不动。`FloatingNavScope` 增加确定性的胶囊显现进度（如 `capsuleProgress = 1 - reveal`，或按 morph 进度推导；稳态折叠=1、展开=0），`headerLeadingInsetOf` 计算 `max(0, 176 * capsuleProgress - horizontalOffset)`，`panelTopInsetOf` 同理按进度缩放，页面头部/自定义左栏避让从 0 连续过渡到 176，不瞬跳。
- `FloatingNavScope.visible` 继续表示胶囊稳态可见（用于既有布尔断言），新增进度字段供头部计算；现有 `headerInsetKey`/拖窗/自定义头部测试按新契约更新。
- 稳态数值：展开面板表面右缘=8+240=248，内容左偏移=256；折叠后内容左偏移=0，胶囊右缘=176，头部避让=176（水平重叠逻辑保留）。

### D3. macOS 红绿灯与原生命中层

- 自绘红绿灯在 `DesktopSidebarHeader` 内随面板表面收缩；折叠前 30% 淡出到 0、展开最后 30% 淡入（不飞入胶囊）；morph 期间 `ExcludeSemantics`/禁用点击避免与移动中的控件冲突。
- 原生近零 alpha 命中层（`setTrafficLightsState` overlay）在 morph 进行中不启用（`centers: null`/隐藏）；展开/预览稳态恢复原中心 overlay，折叠稳态隐藏；切换原子完成，不出现幽灵命中或闪 frame。

### D4. 悬停预览与减少动画

- 预览展开/收起复用同一 morph 进度（可新增独立 `AnimationController` 或把 preview 显隐提升为 `reveal` 0..1），指针离开到收起加滞回/去抖，避免边缘反复进入退出抖；预览不移动内容偏移，只 morph 面板与四键。
- `MediaQuery.disableAnimationsOf` 为真时 `_sidebarReveal.value` 直接到端点、不挂 morph overlay，行为与现有一致。
- 新增测试：固定侧栏与覆盖层折叠/展开 0%、50%、100% 的 morph rect/圆角/四键 x 采样、中途反转、减少动画零时长、morph 中只有一份导航控件且原头部不参与命中/语义、终点与稳态几何相等；预览 morph 与滞回；红绿灯淡出/淡入与命中层时序；全量回归。

## Risks

- 侧栏内容被 clip 后语义/焦点仍在树中；需用 ExcludeSemantics/IgnorePointer 并按现有 overlayFocus 策略处理。
- 预览 morph 与边缘热区交互易抖，需滞回/最短停留；必要时预览可分期先接固定侧栏+覆盖层（同 change 内按任务顺序实现）。
- 既有测试大量以 reveal 结束态/瞬态断言实现；按新契约改为采样几何与稳态无跳帧，不删行为保护。
