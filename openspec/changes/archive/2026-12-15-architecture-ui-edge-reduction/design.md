
## 现状调查（2026-12-15，只读）

**检查机制**：allowlist 在 `doc/architecture/dependency_baseline.json` 的 `allowed_feature_edges`（62 条）；脚本 `.github/scripts/check_architecture_dependencies.py:158` 只校验「实际边 − allowlist」，陈旧条目不报错。HEAD 实测实际边 61 条，`local_comics → reader`（baseline `:152-155`）已陈旧。

**四条边的全部来源**（文件级 import，无遗漏）：

```
features/favorites/creator_platform_names_view.dart -> features/search/search.dart
features/reader/quick_settings_panel.dart           -> features/settings/reader_presets.dart
features/search/aggregated_search_page.dart         -> features/favorites/favorites_display.dart
features/search/search_result_page.dart             -> features/favorites/favorites_display.dart
features/settings/explore_settings.dart             -> features/search/search_profiles.dart
features/settings/settings.dart                     -> features/search/search_profiles.dart   (export)
```

**实施结论**

| 边 | 方案 | 关键配套 |
|---|---|---|
| favorites→search | 改走 `PageJumpTarget(sourceKey, 'search', {...}).jump(context)`（`routing/` 不产生边；`SearchOptions` 本就来自 comic_source） | 无 |
| reader→settings | `quick_settings_panel` 改引 `routing/settings.dart`，barrel 的 `show` 加 `ReaderPresetSelector` | 与 `reader/settings_panel.dart:5` 既有用法对称 |
| search→favorites | 把 `favorites_display.dart` 移到 `lib/components/favorite_display.dart`（该文件零 favorites 依赖，实质已是中立组件） | **必须**同步 `dependency_baseline.json:599` 与 `check_architecture_dependencies.py:245` 的 watched 表，否则该文件的 typed-preference 守卫静默失效 |
| settings→search | 新增 `routing/search.dart`，并删除 `settings.dart:15` 的 re-export（export 也产生边） | 新 routing 文件必须登记进 baseline 的 routing 区块 |

**风险**：`favorites ↔ search` 与 `reader ↔ settings` 各自成对，必须成对清理才真正断环；UI 环本身不报错（脚本只对与 business 相交的环报错），因此删条目不会引入新错误——前提是文件级 import 真的清零。
