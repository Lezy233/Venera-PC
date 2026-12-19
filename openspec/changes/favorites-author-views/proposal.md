# Proposal

## Why

owner 2026-12-19 实机走查反馈（收藏界面的作者相关功能）：

1. 「按作者分栏」当前实现沿用 Apple Music 卷轴式设计：每栏有 highlighted/折叠/展开三态、横向滚动、Shift 滚轮、栏内长按拖动排序、平台名称展开面板等，操作复杂且不符合本应用使用场景；横向手势/拖动与前进后退、拖漫画到标签栏新建等冲突。
2. 现有「创作者」筛选仅针对当前文件夹；owner 实际使用场景是「先想到某位作者 → 筛选该作者 → 挑出包含该作者的收藏夹」，当前无法实现。
3. owner 已确认方向：按作者分栏简化为「纵向作者分组 + 头部」；放弃该模式的横向卷轴、三态与栏内拖动重排；跨文件夹作者场景用「全部文件夹 + 作者筛选/按收藏夹分组」。

## What Changes

- `authorManual` 排序方式改为纵向分组：每个作者一个头部（作者名 + 作品数）加普通卡片网格（沿用当前显示模式/列数）；移除横向滚动、折叠/展开三态、栏内拖动重排与作者头内平台名称展开；平台名称单源搜索保留在创作者筛选/作者管理相关面板。
- 「全部」收藏文件夹的创作者筛选可用：选择作者后结果按收藏夹分组（每组显示收藏夹名与数量），可进入对应文件夹并保留作者筛选；作者别名匹配不变。
- 移除/替换旧的五条作者栏需求，并同步 `favorites/sidebar-sections` 的保护条款（不再要求保留 F10 作者栏状态与排序）。

## Capabilities

### New Capabilities

- `favorites/author-views`：简化后的纵向作者分组视图、作者卡片展示，以及全部文件夹的跨收藏夹作者筛选。

### Modified Capabilities

- `favorites/author-manual-order`：移除「文件夹作者横栏」「三态布局与持久化」「作者分栏卡片悬停反馈」「作者栏独立可靠排序」「作者栏顺序持久化及成员维护」；平台名称单源普通搜索改挂在创作者筛选/作者管理面板。
- `favorites/sidebar-sections`：现有设计与业务保护不再要求保留 F10 作者栏三态/排序，改为指向 `favorites/author-views`。

## Impact

- `lib/features/favorites/author_shelf.dart`（重写为简化纵向分组视图）、`author_shelf_model.dart`（保留 `authorShelves` 分组与别名计算；停用未用交互）、`local_favorites_page.dart`（作者筛选/全文件夹分组/作者头）、`creator_platform_names_view.dart` 调用位置；大量 `author_shelf_*` 测试需按新行为改写或删除旧交互断言。
