# shell/bookshelf-workspace Specification

## Purpose

定义 A 书架型桌面壳层：可收起侧栏、合并顶栏、窄窗覆盖与宽窗偏好还原，并保证布局切换不重建当前内容现场。

## Requirements

### Requirement: A 书架型桌面壳层

桌面 medium/expanded SHALL 使用可收起的左侧书架导航与右侧工作区，工作区顶栏 SHALL 承载当前位置的搜索、历史与标签。macOS 交通灯右侧 SHALL 提供侧栏开关，页面 MUST NOT 自造第二套窗口框架或引入分屏。侧栏 SHALL 以悬浮面板呈现（见 `侧栏悬浮面板与折叠导航组`）。侧边标签栏模式下 macOS 与 Linux 的顶栏控件并入侧边栏顶部，Windows 保持上述顶栏。

#### Scenario: 收起侧栏保留工作现场

- **WHEN** 用户在收藏或搜索中已滚动并选择漫画后收起侧栏
- **THEN** 右侧工作区扩展，当前内容、选择和滚动位置保持，侧栏入口仍可使用

#### Scenario: 顶栏归属右侧工作区

- **WHEN** 用户展开或收起左侧导航
- **THEN** 搜索、历史与标签随右侧工作区调整，不横跨或遮挡左侧导航

#### Scenario: 侧边模式的顶栏归属

- **WHEN** 用户在 macOS 或 Linux 上把标签栏位置设为侧边并展开侧栏
- **THEN** 独立顶栏不再渲染，后退、前进与侧栏开关位于侧边栏顶部

#### Scenario: 侧栏折叠保留悬浮导航组

- **WHEN** 用户在 macOS 或 Linux 的侧边标签栏形态折叠侧栏且没有悬停预览
- **THEN** 内容区左上角出现含侧栏开关、后退、前进的悬浮胶囊，内容顶部有 52 留白；展开侧栏或出预览后胶囊消失且留白归零

### Requirement: 窄窗口覆盖侧栏与宽度偏好恢复

compact 桌面窗口 SHALL 默认退出侧栏；用户主动打开时 SHALL 以浮层覆盖内容，并支持遮罩点击或 Escape 关闭。进入窄窗口 MUST NOT 覆盖用户此前保存的宽窗口侧栏偏好，恢复宽度后 SHALL 还原该偏好。

#### Scenario: 窄窗口打开再关闭侧栏

- **WHEN** 用户在窄窗口打开侧栏并点击内容遮罩
- **THEN** 侧栏关闭，正文尺寸和当前标签现场保持，宽窗口偏好未被改写

#### Scenario: 从窄窗口恢复宽窗口

- **WHEN** 用户进入窄窗口前已收起侧栏，随后恢复宽窗口
- **THEN** 宽窗口仍保持收起，不因窄窗口临时操作自动展开

### Requirement: 一致视觉与可访问反馈

新增壳层和内容控件 SHALL 使用 design-spec 的 token、语义颜色、Material Icons 与 `.tl`。动态强调色 SHALL 只用于当前位置、焦点、主操作与进度；hover、pressed、selected、focus 和 disabled SHALL 可区分，纯图标控件 SHALL 有可访问名称和 tooltip。

#### Scenario: 键盘浏览壳层控件

- **WHEN** 用户仅用 Tab、Enter 和 Space 操作侧栏、搜索与标签
- **THEN** 焦点始终可见，控件名称和状态可朗读，动作只触发一次

### Requirement: 大文字与减少动画

150% 大文字下，漫画卡片 SHALL 统一预留两行标题，导航和控件 SHALL 增加可用高度；完整名称 SHALL 可通过悬停或语义获取。手动及系统减少动画 SHALL 取消非必要位移、淡入和循环动画，且 MUST NOT 隐藏功能或延迟操作。侧栏收起/展开与悬浮胶囊的显隐 SHALL 使用 `AppMotion.emphasized`（250ms）`easeOutCubic` 过渡，手动或系统减少动画生效时 MUST 立即完成（零时长）。

#### Scenario: 长名称在大文字窄窗口中显示

- **WHEN** 用户使用窄窗口、150% 大文字和超长漫画名称
- **THEN** 卡片标题最多两行且无溢出，导航和标签仍可操作，完整名称可获取

#### Scenario: 减少动画时连续切换

- **WHEN** 用户启用减少动画并快速切换标签、预览和侧栏
- **THEN** 状态立即更新，无残留动画层或焦点阻塞

### Requirement: 侧栏悬浮面板与折叠导航组

侧栏 MUST 以悬浮面板呈现：整体内嵌 `AppSpacing.sm`、圆角 `AppRadius.lg`、1px `shellBorder`、`contentSurfaceRaised` 底色，悬停预览与紧凑覆盖层叠加 `AppShadows.floating`；内容偏移在展开时为侧栏列宽，并与面板右缘留出空隙。侧边标签栏形态（macOS/Linux）侧栏折叠或覆盖关闭且无悬停预览、非沉浸时，侧栏开关、后退、前进 MUST 以悬浮胶囊 overlay 留在内容区左上角（宽 `AppSizes.floatingNavWidth`=128、高 `AppSizes.floatingNavHeight`=36、`AppRadius.pill`、`contentSurfaceHigh`、1px `shellBorder`、`AppShadows.floating`），MUST NOT 为内容整体保留顶部占位行/留白；页面头部自行在 leading 侧让出 `floatingNavLeadingInset`。侧栏展开或预览可见时按钮回到侧栏头部，MUST NOT 同时存在两份。

#### Scenario: 侧栏折叠保留悬浮导航组

- **WHEN** 用户在 macOS 或 Linux 的侧边标签栏形态折叠侧栏且没有悬停预览
- **THEN** 内容区左上角出现含侧栏开关、后退、前进的悬浮胶囊，内容顶部不增加整行留白，页面头部左侧让出避让宽度；展开侧栏或出预览后胶囊消失且避让归零

#### Scenario: 侧栏悬浮面板展开

- **WHEN** 用户展开侧栏
- **THEN** 侧栏面板带 8px 内嵌留白、圆角 12、1px 描边与 contentSurfaceRaised 底色，面板右缘与内容左缘之间有 8px 空隙
