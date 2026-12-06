# Tasks

> 环境：`export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897`，Flutter 用 fvm 3.47.7（`.fvmrc`）。

## 1. 现状核查

- [x] 1.1 核对 `_SliverSearchResult` 当前结构：整段包在 `ClickInkWell` 内、点击任意位置跳单源页、三态（loading/error/empty/grid）由自身 `isLoading`/`error`/`comics` 决定、`wantKeepAlive == true`。把结构与行号写入交付说明。验收点：结论指向具体代码位置。
  - 备注：已核对 `aggregated_search_page.dart`：状态字段在 217/225/228 行，整段跳转 `ClickInkWell` 在 278–362 行，三态渲染在 294–359 行，`wantKeepAlive == true` 在 365 行。
- [x] 1.2 核对现场捕获：`captureWorkspaceView()` 现有字段（`keyword`/`input`/`profileId`/`scroll`/`sources`）与 `restoreWorkspaceView()` 的重建顺序（`ValueKey(_keyword)` 重建 `SliverList`）。验收点：说明折叠集合必须在哪一步之前赋值，避免首帧闪回。
  - 备注：已核对 45–78 行捕获/恢复及 163–165 行列表键；折叠集合必须在 `restoreWorkspaceView()` 返回、恢复后的首次 `build()` 创建 `ValueKey(_keyword)` 列表之前赋值。
- [x] 1.3 核对现有测试面：`test/app_shell/workspace_aggregate_state_test.dart` 与 `test/features/search/` 下聚合相关用例是否依赖整段点击。验收点：列出将被影响的用例清单。
  - 备注：受影响入口用例为 `search_profile_flow_test.dart` 的「profile aggregate/full results/Next…」（347 行点来源名）与 `search_display_mode_test.dart` 的「search display mode…」（321 行点来源名）；「aggregate title and cover…」保护结果卡不触发整段跳转，`workspace_aggregate_state_test.dart` 不断言整段点击但需覆盖新增现场字段。

## 2. 实现

- [x] 2.1 标题行重构：左侧保留跳转点击区（`ClickInkWell` + `ListTile`），右侧独立折叠 `IconButton`（`Icons.expand_more`/`Icons.chevron_right`，tooltip 复用 `Collapse`/`Expand`）。验收点：折叠按钮不嵌套在跳转 `InkWell` 内。
  - 备注：已抽出 `_SourceSectionHeader`，左侧 `ClickInkWell` 仅包标题，右侧 `IconButton` 为其兄弟节点并复用既有 tooltip；移除了结果区外层整段跳转容器。实机回归后将折叠摘要由松散 `Flexible` 改为紧约束 `Expanded` 并右对齐，消除摘要未用空间把按钮留在页面中间的问题；新增宽/窄窗口几何用例，验证展开/折叠及多来源下按钮均在标题行右端。
- [x] 2.2 折叠只切换结果区可见性：不 `dispose` 状态、不清 `comics`、不重新 `load()`；`AutomaticKeepAliveClientMixin` 与新 `collapsed` 参数的组合行为验证。验收点：折叠→展开无新增来源请求（用请求计数 fixture 断言）。
  - 备注：仅在结果分支外加 `!widget.collapsed` 条件，保留原 State/keep-alive；`flutter test --no-pub test/features/search/aggregated_search_source_collapse_test.dart` 为 1/1，通过折叠→展开前后 `requests == 1` 断言。
- [x] 2.3 折叠态状态摘要：加载中/失败/无结果复用既有词条，有结果时显示纯数字条数；单行省略，字号与颜色走既有语义角色。验收点：无明显空白折叠态；无新增硬编码颜色/字号。
  - 备注：`_statusSummary` 覆盖 loading/error/empty/count，标题头使用 `AppFontSize.bodySmall` 与 `onSurfaceVariant`、单行省略；计数用例复跑 1/1，通过折叠后标题与纯数字 `1` 共存断言。
- [x] 2.4 折叠集合归页面 State（`Set<String>` 按 sourceKey），并加入 `captureWorkspaceView()` / `restoreWorkspaceView()`（缺失字段视为空集合，类型不符安全回退）。验收点：旧快照恢复不抛异常。
  - 备注：页面按 target 顺序捕获 sourceKey，恢复在首次 build 前清集合并仅接收 List 中的 String；专项测试现为 3/3，通过捕获恢复与无 `collapsed` 旧快照全展开且不抛异常断言。
- [x] 2.5 不可用来源区段（`searchPageData == null` 与 `ComicSource.find == null`）同样接入标题行 + 折叠控件。验收点：两种不可用分支都有折叠控件。
  - 备注：新增 `_UnavailableSearchResult` 复用标题头与不可用提示摘要；专项测试 4/4，通过同一恢复快照中的 missing 与 unsupported 两分支折叠控件及摘要断言。
- [x] 2.6 可访问性：折叠控件可聚焦、Enter/Space 切换、`Semantics` 暴露展开/折叠状态；tab 顺序为「跳转区 → 折叠按钮」。验收点：键盘用例可过；焦点环可见。
  - 备注：折叠控件改为 `Semantics(container: true, label: Collapse/Expand, button: true, expanded: !collapsed, onTap: onToggle)` 包 `ExcludeSemantics(IconButton)`：独立语义节点、只暴露一个按钮、label 非空且复用既有 key；`FocusTraversalGroup` 保证 tab 顺序「标题跳转区 → 折叠按钮」；用例 `Tab Enter Space operate collapse with focus and semantics` 通过（Enter 折叠、Space 展开、焦点保持、`expanded` 为 `Tristate.isFalse`、`requests` 仍为 1）。
- [x] 2.7 文案自查：本次只允许复用 `Collapse`、`Expand`、`Loading`、`No search results found`、`Search source unavailable: @source`；若新增任何 key，必须同时补 `assets/translation.json` 的 zh_CN 与 zh_TW。验收点：新增 key 数量为 0 或两语言均补齐。
  - 备注：新增 key 数为 0；`git diff assets/translation.json` 为空，用到的 `Collapse`/`Expand`/`Loading`/`No search results found`/`Search source unavailable: @source` 在 zh_CN（557/820/998/999/1136 行）与 zh_TW（1645/1955/2133/2134/2271 行）均已存在。

## 3. 测试

- [x] 3.1 新增 widget 测试：折叠后结果区消失、标题与摘要仍在；展开后同一批结果出现且请求计数不变。验收点：请求计数断言，不只断言可见性。
  - 备注：用例 `collapse preserves loaded results and source request count`：折叠后结果条消失、标题与纯数字 `1` 摘要仍在，`sources.first.requests` 长度由 1 → 1；展开后同一批结果回来，仍为 1。
- [x] 3.2 新增误触测试：点击折叠按钮后仍停留在聚合页（未 push `SearchResultPage`）；点击标题区仍进入单源页。验收点：两条方向各一条。
  - 备注：`collapse toggle never opens the single source page`（折叠/展开后 `find.byType(SearchResultPage)` 均为 0）与 `title area still opens the single source page`（点标题后为 1）两条，均通过。
- [x] 3.3 新增现场测试：折叠 A → 捕获 → 恢复 → A 仍折叠；旧格式快照（无 `collapsed` 字段）恢复为全展开。验收点：两条用例。
  - 备注：`collapsed source is captured and restored with workspace view`（折叠 A → 捕获 → 恢复 → A 仍折叠）与 `legacy workspace view without collapsed restores expanded`（旧快照不抛异常且全展开），均通过。
- [x] 3.4 新增不可用来源折叠用例与键盘用例（Tab 到控件 + Enter）。验收点：均可在 `flutter test` 下稳定运行。
  - 备注：`missing and unsupported sources both collapse with summary`（两分支折叠控件 + 摘要）与键盘用例同文件运行，`fvm flutter test --no-pub test/features/search/aggregated_search_source_collapse_test.dart` 稳定 8/8；新增标题行右端几何用例同时通过。
- [x] 3.5 复跑受影响的既有测试（聚合现场、搜索方案、单源结果页入口），零失败零新增 skip。验收点：命令与计数写入交付说明。
  - 备注：布局回归后 `fvm flutter test --no-pub --concurrency=1 test/features/search` → `+77: All tests passed!`，`fvm flutter test --no-pub test/app_shell/workspace_aggregate_state_test.dart` → `+1: All tests passed!`（含搜索方案、显示模式与单源入口），零失败、零新增 skip；首轮并行目录回归的既有 IO 用例失败已单跑及串行复跑排除。

## 4. 自检与交付

- [x] 4.1 `fvm flutter analyze --fatal-infos --fatal-warnings` 保持 0 项（先在 `tool/code_audit` 执行 `dart pub get --enforce-lockfile`）。验收点：0 项。
  - 备注：`tool/code_audit` → `fvm dart pub get --enforce-lockfile` = Got dependencies!；布局回归后根目录 `fvm flutter analyze --no-pub --fatal-infos --fatal-warnings` → `No issues found! (ran in 7.6s)`，整树 0 项（`--no-pub` 避免额外在线 advisory 查询，依赖已按 lockfile 校验）。
- [x] 4.2 `git diff --check` 干净；`pubspec.lock` 零差异。验收点：两项均为空/零差异。
  - 备注：`git diff --check` 无输出（exit 0）；`git diff --stat pubspec.lock` 无输出，零差异。
- [x] 4.3 编写 `delivery.md`：结构现状、改动文件、请求计数证据、命令与计数、局限（多来源真实网络稳定性由 owner 实机验收）。验收点：含以上五节。
  - 备注：已写 `openspec/changes/aggregated-search-source-collapse/delivery.md`，五节齐全（结构现状 / 改动文件 / 请求计数证据 / 命令与计数 / 局限）。

## 5. 真实入口验收（待 owner）

- [x] 5.1 用 ≥3 个来源的搜索方案实际聚合搜索：逐一折叠/展开，确认无新请求、无空白、滚动顺畅；点击标题仍进单源页。验收点：与 spec 场景逐条一致。
  - 备注：owner 实机验收通过 2026-12-07
- [x] 5.2 折叠后切换标签再返回、重启应用恢复同一标签，确认折叠状态与关键词/来源一致。验收点：两条路径均验证并记录。
  - 备注：owner 实机验收通过 2026-12-07
