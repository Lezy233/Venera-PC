# Spec Delta

## Purpose

对 `shell/bookshelf-workspace` 的增量修订：折叠侧栏悬浮导航组改 overlay 与页面头部共行，移除内容顶部 52 预留行。

## MODIFIED Requirements

### Requirement: 侧栏悬浮面板与折叠导航组

侧栏 MUST 以悬浮面板呈现：整体内嵌 `AppSpacing.sm`、圆角 `AppRadius.lg`、1px `shellBorder`、`contentSurfaceRaised` 底色，悬停预览与紧凑覆盖层叠加 `AppShadows.floating`；内容偏移在展开时为侧栏列宽，并与面板右缘留出空隙。侧边标签栏形态（macOS/Linux）侧栏折叠或覆盖关闭且无悬停预览、非沉浸时，侧栏开关、后退、前进 MUST 以悬浮胶囊 overlay 留在内容区左上角（宽 `AppSizes.floatingNavWidth`=128、高 `AppSizes.floatingNavHeight`=36、`AppRadius.pill`、`contentSurfaceHigh`、1px `shellBorder`、`AppShadows.floating`），MUST NOT 为内容整体保留顶部占位行/留白；页面头部自行在 leading 侧让出 `floatingNavLeadingInset`。侧栏展开或预览可见时按钮回到侧栏头部，MUST NOT 同时存在两份。

#### Scenario: 侧栏折叠保留悬浮导航组

- **WHEN** 用户在 macOS 或 Linux 的侧边标签栏形态折叠侧栏且没有悬停预览
- **THEN** 内容区左上角出现含侧栏开关、后退、前进的悬浮胶囊，内容顶部不增加整行留白，页面头部左侧让出避让宽度；展开侧栏或出预览后胶囊消失且避让归零

#### Scenario: 侧栏悬浮面板展开

- **WHEN** 用户展开侧栏
- **THEN** 侧栏面板带 8px 内嵌留白、圆角 12、1px 描边与 contentSurfaceRaised 底色，面板右缘与内容左缘之间有 8px 空隙
