# Proposal

## Why

`doc/design-audit-2026-12-27.md` 中 A-01–A-10 已在上一轮登记但未返工：真实圆弧/自绘路径、非零 default elevation、裸黑白色、其余三处 `ReorderableListView` 默认矩形拖拽代理。owner 2026-12-27 要求继续清理这批设计一致性债务。

## What Changes

- A-01/A-02/A-03/A-04/A-05/A-08：键位胶囊、章节滑动指示器、滚动指示器自绘路径、收藏搜索框 off-scale 圆角、归档下载对话框 ExpansionTile 形状、详情 Shimmer 硬编码色迁移到超椭圆/自绘超椭圆路径/主题 token。
- A-06/A-10：非零/条件 `elevation` 改 `AppShadows.floating` 或平面 + 超椭圆表面；对话框/遮罩/阴影/白色高光等裸黑白色迁移到 `ColorScheme` 语义角色（scrim/shadow/onContainer 等）；墨水屏硬件纯黑/纯白与封面图片叠加纯白/黑登记为设计例外 E-18/E-19。
- A-09：抽共享超椭圆拖拽代理，横向标签条、收藏文件夹排序、阅读模式方案三处 `ReorderableListView` 全部提供 `proxyDecorator`。
- 收口：收缩静态门禁白名单（仅保留超椭圆入参/已登记例外），补测试/审计矩阵/审计清单状态，`design-spec.md` 升 v0.13 增 E-18/E-19。

## Capabilities

### Modified Capabilities

- `design-system/design-consistency`：拖拽代理要求覆盖全部 `ReorderableListView`；审计门禁白名单仅限设计例外/超椭圆入参，缺陷清单必须清零或登记例外。

## Impact

- `lib/features/settings/keyboard_shortcuts.dart`、`lib/features/reader/{chapter_swipe_indicator,eink_refresh,brightness}.dart`、`lib/components/{scroll,menu,message,appbar,button,flyout,pop_up_widget,side_bar,async_confirm_dialog,input_dialog,select_dialog}.dart`、`lib/foundation/app_page_route.dart`、`lib/features/comic_details/{comic_page,archive_download_dialog,favorite}.dart`、`lib/features/favorites/{local_favorites_page,favorites_page,favorite_actions,favorite_metadata_dialog,folder_order_dialog}.dart`、`lib/app_shell/workspace/workspace_tab_strip.dart`、`lib/features/settings/{reader_presets,logs,setting_components,settings_panel}.dart`、`lib/features/comic_widgets/comic_tile.dart`、`test/design/`、`doc/design-audit-2026-12-27.md`。
