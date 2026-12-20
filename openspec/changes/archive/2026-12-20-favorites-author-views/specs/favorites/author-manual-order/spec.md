# Spec Delta

## Purpose

对 `favorites/author-manual-order` 的增量修订：移除旧的三态横向作者分栏能力（由 `favorites/author-views` 的纵向作者分组与跨收藏夹作者筛选取代）；平台名称单源搜索保留在创作者筛选/作者管理面板。

## MODIFIED Requirements

### Requirement: 平台名称单源普通搜索

创作者筛选/作者管理中的平台名称面板 MUST 读取 `CreatorPlatformNamesStore` 并按 sourceKey 分组，同源多名称分别显示；展示及空态 MUST NOT 发起网络请求。可用名称点击 MUST 按 `creator_platform_names_view.dart::_search` 语义读取绑定来源点击时 `SearchPageData` 当前默认选项，打开一次 `SearchResultPage(text: 名称, sourceKey: 绑定来源, options: 默认值)`。MUST NOT 经过作者转换/聚合或请求其他来源。失效来源 MUST 保留记录、显示「来源不可用」并禁用点击。

#### Scenario: 同名来源不混淆

- **WHEN** A、B 来源同名，用户在创作者筛选/作者管理面板点击绑定 A 的名称
- **THEN** 面板展示本身 0 网络，点击后仅 A 普通搜索一次且使用 A 当前默认选项，B/作者转换/聚合请求为 0，F8 记忆不变

## REMOVED Requirements

### Requirement: 文件夹作者横栏

**Reason**: owner 2026-12-19 决定以纵向作者分组取代旧的作者栏视图（见 `favorites/author-views`「纵向作者分组视图」），不再使用栏式/横向模型。

**Migration**: 由 `favorites/author-views` 的纵向作者分组规则取代；多作者与未知作者语义保留。

### Requirement: 三态布局与持久化

**Reason**: 三态（collapsed/normal/expanded）、横向卷轴与状态持久化不符合应用场景，与前进后退手势冲突，owner 决定取消。

**Migration**: 无替代状态；纵向分组统一显示常规网格，不再持久化作者栏状态。

### Requirement: 作者分栏卡片悬停反馈

**Reason**: 该需求服务于旧作者栏折叠横条/三态网格实例隔离；纵向分组复用通用卡片悬停反馈。

**Migration**: 使用收藏卡片通用 hover/选中/多选逻辑（`favorites/author-views` 保留卡片交互）。

### Requirement: 作者栏独立可靠排序

**Reason**: owner 同意放弃作者分栏模式下的拖动重排；该排序与拖动交互一并取消。

**Migration**: 无需替代；作者分组内部顺序沿用完整文件夹成员顺序投影，不提供组内重排。

### Requirement: 作者栏顺序持久化及成员维护

**Reason**: 作者栏独立排序取消后不再维护独立的每作者顺序；既有数据库表/字段保留以兼容历史数据，但不再作为 UI 行为要求。

**Migration**: 不再写入或依赖 `authorShelfOrders`；历史数据保留只读兼容。
