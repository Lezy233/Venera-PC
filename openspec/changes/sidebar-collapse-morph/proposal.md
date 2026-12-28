# Proposal

## Why

owner 2026-12-28 反馈：侧边栏折叠/展开目前是面板先滑出消失、胶囊再突然出现，没有连续过渡；希望悬浮窗内的四个导航按键平滑移动到胶囊出现时的位置，同时侧边栏外框从大矩形连续收缩成悬浮胶囊形状。

## What Changes

- 新增侧栏 morph 过渡层：固定侧栏折叠/展开、紧凑覆盖层开关与悬停预览显隐时，用同一个几何进度在 250ms（`AppMotion.emphasized` / easeOutCubic）内把面板表面从完整面板矩形连续插值到悬浮胶囊（x/y 固定 sm 边距，宽 240→168，高 窗高−16→36，超椭圆半径 `AppRadius.lg`→胶囊半高半径，底色 `contentSurfaceRaised`→`contentSurfaceHigh`，阴影/边框保持）。
- 完整侧栏内容（标签列表/设置入口等）在前段快速淡出并被 morph 矩形裁切，不做压缩重排；展开时后段淡入。
- 过渡期间只渲染一份 `DesktopWorkspaceNavControls`：水平位置从展开头部槽（表面内 80 / 窗口 x≈88）插值到胶囊内 padding（表面内 4 / 窗口 x≈12），垂直中心保持 26；动画中再点开关可中途反转，终点几何与稳态侧栏/胶囊完全一致无跳帧。
- 头部避让与胶囊显现进度联动：`FloatingNavScope` 暴露过渡进度，页面头部 leading 避让从 0 连续过渡到 `floatingNavLeadingInset`(176)，不再在动画结束瞬间跳变；内容区滑动沿用现有 reveal 同步。
- macOS 自绘红绿灯在折叠前段淡出、展开后段淡入；原生近零 alpha 命中层在 morph 期间隐藏，稳态（侧栏展开/预览/顶部形态）恢复，不出现幽灵命中或可见跳变。
- 悬停预览复用同一 morph 并带指针滞回，避免边缘反复进出导致抖动；`MediaQuery.disableAnimationsOf` 为真时零时长直达终态。
- 新增/更新 `design-system/desktop-shell` 规格与 design-spec v0.17；补充 0%/50%/100% 帧几何、反转、reduce-motion、单份控件/无重复命中测试。

## Capabilities

### Modified Capabilities

- `design-system/desktop-shell`：侧栏过渡从「滑出后挂载胶囊」升级为面板与胶囊连续形变 + 四键飞位；更新侧栏动效要求并新增「侧栏折叠胶囊形变过渡」。

## Impact

- `lib/components/bookshelf_workspace.dart`、`lib/components/floating_nav_scope.dart`、`lib/components/desktop_top_bar.dart`、`lib/components/desktop_traffic_lights.dart`、相关 `test/app_shell`、`test/design` 审计矩阵与 `design-spec.md`。
