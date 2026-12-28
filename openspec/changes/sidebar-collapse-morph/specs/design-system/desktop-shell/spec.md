# Spec Delta

## MODIFIED Requirements

### Requirement: 无涟漪指针反馈与侧栏过渡

桌面指针交互 MUST NOT 播放 Material 触屏涟漪：`ThemeData.splashFactory` MUST 为 `NoSplash.splashFactory`，按下/hover 反馈使用 hover/pressed 叠加或明确底色切换。侧栏与导航形态的收起/展开 MUST 具备 250ms（`AppMotion.emphasized`）`easeOutCubic` 过渡，面板与内容偏移/头部避让同步进行，并遵循「侧栏折叠胶囊形变过渡」的面板形变与四键飞位；拖拽 resize MUST 跟手、不加动画；`MediaQuery.disableAnimationsOf` 为真时过渡时长 MUST 归零。

#### Scenario: 桌面点击无涟漪

- **WHEN** 用户在桌面端点击按钮、列表行或标签
- **THEN** 不出现 Material 圆形涟漪，只有 hover/pressed 底色或叠加变化

#### Scenario: 侧栏收起有过渡

- **WHEN** 用户点击侧栏开关收起或展开侧栏
- **THEN** 侧栏面板表面、四个导航控件与内容偏移/头部避让在 250ms 内连续平滑过渡，不瞬移

#### Scenario: 减少动画立即完成

- **WHEN** 用户启用减少动画后切换侧栏
- **THEN** 状态立即更新，无残留动画层

## ADDED Requirements

### Requirement: 侧栏折叠胶囊形变过渡

侧边标签栏的固定侧栏、紧凑覆盖层与悬停预览显隐 MUST 通过同一 morph 层在 `AppMotion.emphasized`（250ms）`easeOutCubic` 连续形变：面板表面由完整矩形（宽 240/高 窗高−16，`AppRadius.lg`）形变为胶囊（宽 168/高 36，`contentSurfaceHigh`），左上锚点恒为原胶囊（8, 8），圆角按实际半高（18）↔12 插值。四键只渲染一份且在裁切层之外由表面内 x 80 滑到 4（y 中心 26），不被圆角遮罩；内容淡出裁切，避让 0↔176 插值，红绿灯分段淡入淡出且 morph 期间原生命中层隐藏，预览带滞回。终点与稳态零跳帧、中途可反转、减少动画零时长。

#### Scenario: 折叠时面板形变与四键飞位

- **WHEN** 用户在固定侧栏展开时点击折叠侧栏
- **THEN** 面板外框从大矩形连续收缩为左上角胶囊、完整内容淡出裁切，同一组四个导航控件从头部水平滑到胶囊位置；动画中点存在中间宽高与中间 x 坐标，终点与稳态胶囊完全重合且无第二份按钮

#### Scenario: 展开逆向

- **WHEN** 用户点击折叠胶囊的侧栏开关展开
- **THEN** morph 反向播放：胶囊扩展回完整面板，四键从胶囊位置滑回头部，红绿灯与侧栏内容在末段淡入，头部避让从 176 连续回到 0

#### Scenario: 中途反转与减少动画

- **WHEN** 过渡进行到一半用户再次点击开关
- **THEN** 动画从当前进度平滑反向到新目标，不重置跳帧；减少动画启用时直接到达终态且无残留 morph 层

#### Scenario: 悬停预览形变

- **WHEN** 指针从左缘热区触发悬停预览或离开预览区域
- **THEN** 预览面板与四键使用同一 morph 过渡并带滞回，不因边缘抖动反复闪动

#### Scenario: 红绿灯与命中层时序

- **WHEN** macOS 侧边标签栏形态发生折叠/展开 morph
- **THEN** 自绘红绿灯按前/后 30% 淡出/淡入，morph 期间无原生幽灵命中，稳态恢复原生命中层
