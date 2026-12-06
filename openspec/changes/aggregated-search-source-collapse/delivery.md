# 交付说明 · aggregated-search-source-collapse

## 1. 结构现状（实施前基线）

文件：`lib/features/search/aggregated_search_page.dart`

- 状态字段：`isLoading`（217 行）、`error`（225 行）、`comics`（228 行）；`wantKeepAlive == true`（365 行）。
- 改动前 `_SliverSearchResult` 把 **整个区段** 包在 `ClickInkWell` 内（278–362 行）：点标题、点结果卡边缘、点空白都会 push `SearchResultPage`。
- 三态（loading / error / empty / grid）由自身 `isLoading` / `error` / `comics` 决定，渲染在 294–359 行。
- 现场捕获/恢复：`captureWorkspaceView()`（45–78 行）只存 `keyword` / `input` / `profileId` / `scroll` / `sources`；`restoreWorkspaceView()` 用 `ValueKey(_keyword)` 重建 `SliverList`（163–165 行）。因此折叠集合必须在 `restoreWorkspaceView()` 内、列表首次 build 之前赋值，否则首帧会闪回展开态。
- 受影响既有用例：`search_profile_flow_test.dart`（profile aggregate / full results / Next…，347 行点来源名）、`search_display_mode_test.dart`（321 行点来源名）；`aggregate title and cover…` 依赖结果卡不触发整段跳转；`workspace_aggregate_state_test.dart` 需覆盖新增现场字段。

## 2. 改动文件

| 文件 | 改动 |
| --- | --- |
| `lib/features/search/aggregated_search_page.dart` | +161 / −26：新增 `Set<String> _collapsed` 与 `_toggleSource`；`captureWorkspaceView()` 增加 `collapsed` 列表、`restoreWorkspaceView()` 先清空再读（缺失 / 类型不符 → 空集合）；抽出 `_SourceSectionHeader`（左 `ClickInkWell` 仅包标题，右侧独立 `IconButton` 折叠控件，兄弟节点不嵌套）；结果区只在 `!collapsed` 时渲染，State 与 keep-alive 保留；`_statusSummary` 复用 `Loading` / 既有错误 / `No search results found` / 纯数字条数；`_UnavailableSearchResult` 让两种不可用来源同样可折叠；`Semantics` 暴露可读 label、button 与 expanded 状态。实机回归后，折叠摘要由松散 `Flexible` 改为紧约束 `Expanded` 并右对齐，避免未分配空间把右侧按钮留在页面中间；标题与摘要均单行省略。 |
| `test/features/search/aggregated_search_source_collapse_test.dart` | 新增 9 条 widget 用例（下方清单），含展开/折叠、多来源与 360px 窄窗口下按钮右端几何断言。 |
| `openspec/changes/aggregated-search-source-collapse/tasks.md` | 逐条勾选 + 备注（2.6 → 4.3）。 |

未改动：`proposal.md` / `design.md` / `specs/` / `openspec/specs/` / `assets/translation.json`（新增 key 数为 0）/ `pubspec.lock`。

## 3. 请求计数证据

- `collapse preserves loaded results and source request count`：初始 `sources.first.requests` 长度 1 → 折叠 → 仍为 1（结果区消失、标题与 `1` 摘要共存）→ 展开 → 仍为 1，结果卡原地复用。断言对象是 fixture 的请求列表长度，不是可见性。
- 键盘用例末尾同样断言 `sources.first.requests` 长度 1（折叠 + 展开后无新增请求）。

## 4. 命令与计数

```
cd ~/Documents/Code/Projects/Venera-PC
fvm flutter test --no-pub test/features/search/aggregated_search_source_collapse_test.dart --reporter expanded
  → 00:05 +9: All tests passed!
    （折叠请求计数 / 现场捕获恢复 / 旧快照全展开 / 不可用来源摘要 /
      标题行右端与窄窗口几何 / 折叠按钮不跳转 / 标题区跳转 / Tab+Enter+Space 语义）
fvm flutter test --no-pub --concurrency=1 test/features/search --reporter expanded
  → 01:21 +78: All tests passed!（零失败、零新增 skip）
fvm flutter test --no-pub test/app_shell/workspace_aggregate_state_test.dart --reporter expanded
  → 00:17 +1: All tests passed!（零失败、零新增 skip）
cd tool/code_audit && fvm dart pub get --enforce-lockfile
  → Got dependencies!（lockfile 未变）
fvm flutter analyze --no-pub --fatal-infos --fatal-warnings
  → No issues found!（整树 7.6s，0 项）
git diff --check → 无输出
git diff --stat pubspec.lock → 无输出（零差异）
```

## 5. 局限

- 多来源真实网络下的稳定性（超时、403、Cloudflare 校验）由 owner 实机验收（tasks 5.1 / 5.2），本变更只用可控 fixture 覆盖；标题行布局缺陷已按截图修复并补几何回归，仍需 owner 在真实入口复核。
- 折叠状态只按 `sourceKey` 记忆，不区分同一来源的不同选项组合（与现场保存的 `sources` 顺序一致）。
