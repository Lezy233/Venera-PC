# 交付说明

## 1. 四条边的前后对比

| 边 | 旧 | 新 |
|---|---|---|
| favorites→search | `creator_platform_names_view` import `features/search/search.dart` | 改走 `PageJumpTarget(sourceKey, 'search', {...}).jump(context)`（`routing/` 不产生边） |
| reader→settings | `quick_settings_panel` import `features/settings/reader_presets.dart` | 改引 `routing/settings.dart`，barrel 的 `show` 补 `ReaderPresetSelector`（与 `reader/settings_panel.dart` 既有用法对称） |
| search→favorites | 两个搜索页 import `features/favorites/favorites_display.dart` | 文件下沉为 `components/favorite_display.dart`（该文件零 favorites 依赖，实质已是中立组件） |
| settings→search | `explore_settings` import + `settings.dart` 的 **re-export** | 新增 `routing/search.dart`，删除 re-export（export 同样产生边） |

## 2. allowlist 差分

`allowed_feature_edges` **62 → 58**，四条边全部移除，未新增任何条目。

顺带补登 4 个未分类文件（此前 `Unclassified library file` 报警）：`components/bookshelf_preview.dart`、`foundation/trackpad_swipe.dart`（UI），`components/deferred_tap.dart`、`features/comic_source/source_author_rules.dart`（business）。

## 3. 关键风险处置

- **下沉 `favorites_display.dart` 时若只改 baseline 而漏改检查脚本的 watched 表，该文件的 typed-preference 守卫会静默失效** —— 两者都已同步（`check_architecture_dependencies.py:245` 与 baseline 的 `ui_files`）。
- 新增 `routing/search.dart` 必须登记进 baseline 的 routing 区块，否则 `Unclassified library file` 红灯；已登记。

## 4. 命令与计数

- `python3 .github/scripts/check_architecture_dependencies.py` → `Architecture dependency baseline is clean.`
- `fvm flutter analyze --fatal-infos --fatal-warnings` → **0 项**
- `test/features/settings|reader|favorites|search` → **1920 通过 / 23 跳过 / 0 失败**
- 全量 `tool/test.sh` → **5934 通过 / 150 跳过 / 0 失败**
- `pubspec.lock` 零差异

## 5. 局限

- feature 级强连通分量仍有一个 7 元环（`comic_details, favorites, history, local_comics, reader, search, sync`）。脚本只对与 business 文件相交的环报错，UI 环属允许范围；要彻底断开需要逐对清理，本轮只清了指定的 4 条。
- 检查器对**陈旧条目**不报错（只校验「实际边 − allowlist」），因此 allowlist 里可能仍有已失效的条目；本轮未做全量清理。
