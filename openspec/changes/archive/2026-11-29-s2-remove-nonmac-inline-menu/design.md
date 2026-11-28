# Design

## Context

`DesktopInlineMenuBar`（`lib/components/desktop_top_bar.dart`）只在非 macOS 渲染（`window_frame.dart:437` 的 `if (!App.isMacOS)`）。它包含 File（设置/搜索/关闭窗口）、View（左右侧栏/全屏）、Navigate（首页/收藏/探索/分类/返回）、Reader（阅读设置/章节/缩略图）、Help（关于/GitHub）五组。

现有其他入口：
- 设置：`openSettingsAction` 有快捷键 `Ctrl+,`；侧栏 `FavoritesFolderSidebar` 底部已有设置按钮。
- 导航：`GlobalShortcutTarget` 的 `app.goHome/…`（Ctrl+1–4）。
- 侧栏：`DesktopBookshelfToggle` 图标按钮存在；`app.toggleLeftSidebar/RightSidebar` 快捷键存在。
- 返回：顶栏已有 Back 图标按钮。
- 关闭窗口：窗口系统关闭按钮；需要确认是否需要自绘入口。
- 全屏、关于、GitHub：需逐项核对是否有其他入口。

## Decisions

### 1. 直接删除内联菜单组件与其渲染

不保留“可配置显示”的开关：owner 希望非 macOS 不再出现这一排按钮，保留开关会留下两条设计分支。删除 `DesktopInlineMenuBar` 及其 `_InlineMenu`/`_InlineItem` 私有类型，移除 `window_frame.dart` 的渲染条件；清理不再使用的 `.tl` 文案。

### 2. 逐项迁移或确认可达，而不是整组丢弃

实现前先做一张“原菜单项 → 新入口”对照表（交付说明中列出）：
- 设置 → 侧栏底部设置按钮或 `Ctrl+,` 快捷键；若认为不够显性，可在顶栏加一个设置图标（需与设计契约一致，避免新增第二套按钮组）。
- 首页/收藏/探索/分类 → Ctrl+1–4 与侧栏导航；若侧栏被收起，导航仍应可从侧栏开关恢复。
- 侧栏、全屏 → 顶栏侧栏开关、F12/`reader.toggleFullscreen`。
- 返回 → 顶栏 Back 按钮。
- 关闭窗口 → 系统窗口控件；若确认需要应用内入口，移入设置页或顶栏。
- 关于、GitHub → 设置页“关于”已有入口，删除菜单项即可。

### 3. macOS 菜单保持不动

`DesktopApplicationMenuBar` 的 `PlatformMenu` 内容不变；`keyboard_shortcuts_test` 中引用 `DesktopApplicationMenuBar.menus` 的断言继续有效，只更新依赖内联菜单的实现细节。

## Risks / Trade-offs

- [某功能失去唯一入口] → 实现前做对照表逐项确认，测试覆盖关键快捷键；若发现无入口，补到现有点位而不是重建菜单。
- [删除组件后残留引用导致编译失败] → 全量 `flutter test` 与 analyze 把关。
- [翻译词条残留] → 清理后检查 `assets/translation.json` 是否仍有未被引用的菜单词条。

## Migration Plan

无数据迁移；纯 UI 移除与入口调整，随下次发布生效。
