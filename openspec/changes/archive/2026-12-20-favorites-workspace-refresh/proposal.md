# Proposal

## Why

owner 2026-12-19 实机走查反馈（收藏界面布局）：

1. 侧边标签栏形态下，收藏页专用的「文件夹栏 / 右侧筛选栏」两个开关驻留在全局标题栏（`DesktopLayoutControls`）；顶栏隐藏或折叠胶囊出现后按钮找不到。
2. 侧边标签栏形态下收藏页左侧目录是页内覆盖选择器，点击文件夹触发 `onSelected` 自动关闭选择器，目录栏被收起，违背常驻左栏的使用习惯。
3. 设置分散：页头有显示模式按钮与「更多」，右侧栏有排序/阅读状态/创作者/标签；希望收敛成「页头一个入口 + 右侧栏集中承载」。
4. 排序方式不持久化：在单文件夹右栏「排序」改为其他方式，切到别的文件夹再切回，仍显示「手动」。

owner 已确认方向：收藏页专属开关收回收藏页自身；宽屏左侧文件夹栏常驻、点文件夹不收起；右栏统一承载显示/排序/筛选；修复排序持久化。

## What Changes

- 移除壳层（`WindowFrame` 顶栏、`BookshelfWorkspace` 工具栏/折叠胶囊等）对收藏页专用侧栏按钮的承载；`FavoritesPage`/`LocalFavoritesPage` 页头 leading 放文件夹栏开关、actions 放「视图与筛选」开关（带激活指示）。
- 宽屏收藏页：左侧文件夹栏为常驻可折叠/可调宽面板，状态持久；点击文件夹仅切换选中，不折叠；窄窗/compact 才用覆盖选择器（选中后可关闭）。
- 右侧栏统一为「显示（封面/列表、列数）+ 排序 + 筛选（阅读状态/创作者/标签）」；页头只保留一个「视图与筛选」入口与「更多」动作，不再单独放显示模式按钮或宽屏筛选弹窗触发。
- 修复每文件夹排序方式持久化：修复切换文件夹后回退「手动」的缺陷，并补切换文件夹/重开/重启保持的回归测试。

## Capabilities

### Modified Capabilities

- `favorites/sidebar-sections`：竖向标签栏模式收藏页分组导航改为常驻左栏、点击文件夹不自动收起；窄窗保留覆盖选择器。

### New Capabilities

- `favorites/workspace-layout`：收藏页专属侧栏开关位置、左侧文件夹栏常驻规则、右侧栏统一内容与页头入口、排序方式按文件夹持久化。

## Impact

- `lib/features/favorites/favorites_page.dart`、`local_favorites_page.dart`、`network_favorites_page.dart`、`side_bar.dart`，`lib/components/window_frame.dart`、`bookshelf_workspace.dart`、`desktop_top_bar.dart`（移除收藏专用 `DesktopLayoutControls` 渲染）；相关测试。
