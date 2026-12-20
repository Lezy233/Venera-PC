# favorites/author-manual-order Specification

## Purpose
定义本地收藏文件夹的作者分栏、三态布局、每作者独立排序、卡片悬停反馈及平台名称单源搜索，保护身份隔离、可靠保存和既有手势。设计细节见openspec/changes/archive/2026-11-06-favorite-author-manual-order/design.md。

## Requirements

### Requirement: 平台名称单源普通搜索

创作者筛选/作者管理中的平台名称面板 MUST 读取 `CreatorPlatformNamesStore` 并按 sourceKey 分组，同源多名称分别显示；展示及空态 MUST NOT 发起网络请求。可用名称点击 MUST 按 `creator_platform_names_view.dart::_search` 语义读取绑定来源点击时 `SearchPageData` 当前默认选项，打开一次 `SearchResultPage(text: 名称, sourceKey: 绑定来源, options: 默认值)`。MUST NOT 经过作者转换/聚合或请求其他来源。失效来源 MUST 保留记录、显示「来源不可用」并禁用点击。

#### Scenario: 同名来源不混淆

- **WHEN** A、B 来源同名，用户在创作者筛选/作者管理面板点击绑定 A 的名称
- **THEN** 面板展示本身 0 网络，点击后仅 A 普通搜索一次且使用 A 当前默认选项，B/作者转换/聚合请求为 0，F8 记忆不变
