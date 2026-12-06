# Design

## Context

设计契约对齐（`design-spec.md`）：区段标题沿用内容区列表语义（§7.3 list-detail），折叠控件图标尺寸/颜色走 `AppSizes.shellIconSize` 与语义角色（§5、§2.6），摘要用 `AppFontSize.bodySmall` + `onSurfaceVariant`；不新增硬编码颜色、尺寸或阴影。

`AggregatedSearchPage` 是一个 sliver 列表：`SliverSearchBar` + `SliverList`，每个 `_targets` 项渲染一个 `_SliverSearchResult`。`_SliverSearchResult` 是 `StatefulWidget`，用 `AutomaticKeepAliveClientMixin` 保住已加载数据，`load()` 在 `initState` 触发一次，结果/错误/加载三态由自身状态决定。

页面通过 `WorkspaceViewState` 参与标签现场：`captureWorkspaceView()` 已保存 `keyword`、`input`、`profileId`、`scroll`、`sources`，`restoreWorkspaceView()` 恢复并用 `ValueKey(_keyword)` 重建列表。

区段当前结构：

```
ClickInkWell(onTap: -> SearchResultPage(...))
  Column(
    ListTile(title: source.name),
    loading ? shimmer : error/empty : grid,
  )
```

问题：点击任何位置都跳转，没有折叠位；一旦加折叠按钮而在 `ClickInkWell` 内部，点击会同时折叠并跳转。

## Decisions

### 1. 标题行重构：跳转区与折叠区分开

把标题行改为 `Row`：

- 左侧 `Expanded` 内保留原「进入单源结果页」的点击区（`ClickInkWell` + `ListTile`，`mouseCursor: click`）；
- 右侧独立 `IconButton`（折叠/展开），`tooltip` 用既有 `Collapse`/`Expand`，`icon` 用 `Icons.expand_more` / `Icons.chevron_right`（`AppSizes.shellIconSize` 语义尺寸）；
- 折叠按钮不嵌套在跳转 `InkWell` 内，点击不会跳转。

### 2. 折叠只影响 `Column` 的结果区

折叠时隐藏 shimmer / 错误行 / 网格，保留标题行；`_SliverSearchResultState` 的数据、`AutomaticKeepAliveClientMixin` 与滚动控制器都不销毁。展开时直接复用内存中的 `comics`，不调用 `load()`，因此不产生新请求，也不改变分页游标。

理由：聚合搜索的价值在于一次性看到多源结果，折叠是「临时让位」，不是「取消加载」。

### 3. 折叠状态归属与现场恢复

折叠状态用 `Set<String> _collapsed`（按 `sourceKey`）保存在页面 State，并：

- 渲染时传给每个 `_SliverSearchResult`（`collapsed` + `onToggle`），保持 `ValueKey(target.sourceKey)` 身份稳定；
- `captureWorkspaceView()` 增加 `collapsed: List<String>`，`restoreWorkspaceView()` 读取并回填；缺失字段按「无折叠」处理，保证旧快照可读；
- 不写入 `appdata.settings`，不给折叠状态单独建偏好键。

注意 `restoreWorkspaceView` 目前用 `ValueKey(_keyword)` 包住整个 `SliverList`，恢复时列表会重建：折叠集合必须在重建前赋值，否则首帧会闪回展开态。

### 4. 折叠态的状态摘要

折叠后标题行右侧（折叠按钮左侧）显示一行 `onSurfaceVariant` 摘要，来源为既有状态：

| 状态 | 摘要 |
|---|---|
| 加载中 | `Loading`.tl |
| 失败 | 既有错误文案（含 `Search source unavailable: @source`） |
| 空结果 | `No search results found`.tl |
| 有结果 | 纯数字条数（不新增文案） |

摘要 `maxLines: 1`、`overflow: ellipsis`，不引入新颜色/字号（`AppFontSize.bodySmall` + `onSurfaceVariant`，按 `design-spec.md` §2.5/§2.6）。

### 5. 可访问性与键盘

折叠控件是标准 `IconButton`：可获得焦点、Enter/Space 触发、`tooltip` 提供语义（`Semantics(button: true, expanded: ...)` 或依赖 `IconButton` 默认可访问性）。`FocusTraversalGroup` 保持标题行内 tab 顺序为「跳转区 → 折叠按钮 → 内容」。

### 6. 失败/不可用来源同样可折叠

`ComicSource.find` 返回 `null` 或 `searchPageData == null` 的区段目前渲染一行提示；本次把它们也纳入可折叠区段（标题 + 折叠按钮 + 提示行），否则来源失效时无法让出空间。

## Risks / Trade-offs

- [折叠后用户可能以为数据丢了] → 摘要常显状态与条数；展开不重新请求，恢复即时。
- [区段结构重排可能影响既有「点击进单源结果页」测试] → 保留原点击语义，测试改为点击标题区而不是整段；新增断言「点击折叠按钮不跳转」。
- [现场捕获新增字段影响旧快照兼容] → `restoreWorkspaceView` 对缺失/类型不符字段回退为空集合，并加一条旧格式快照恢复测试。
- [折叠状态存进标签现场会跨重启保留] → 属有意行为（与关键词/滚动一致），不额外提供全局偏好。

## Migration Plan

无数据迁移。工作区快照新增可选字段 `collapsed`，旧快照缺字段按展开处理；旧版本读新快照会忽略未知字段（既有 `restoreWorkspaceView` 只取已知键），不破坏兼容。
