# 交付说明

## 1. 规则变化

旧：取标题开头第一个「不在内置元数据表里」的括号组。
新：取第一个「不在内置元数据表**也不在用户黑名单**里」的括号组。

样本 `[遊戲CG][NEKOPARA After][有碼]` 在用户黑名单含「遊戲cg」时解析为 `NEKOPARA After`；黑名单为空时行为与旧实现一致（回退，不返回 null）。

## 2. 黑名单来源与维护

- **内置项**：仍由 `_metadataGroups` / `_metadataTerms` 决定，设置里只读展示（`builtInAuthorBlacklistEntries`）。
- **用户项**：新设置键 `AuthorPreferences.titleBlacklist`（global），保存前做归一化（小写 + 去空白）；设置入口在「设置 → Explore」，可添加、删除、恢复默认。
- 解析时以参数形式接受黑名单，未传时读当前全局设置，因此**改完立即生效**，无需重启。

## 3. 改动文件

| 文件 | 内容 |
|---|---|
| `lib/features/comic_source/source_author_rules.dart` | `_isMetadata` 并入用户黑名单；`authorFromWnacgTitle` 支持注入黑名单（测试用）；导出内置项清单 |
| `lib/foundation/application_preferences.dart` / `preferences.dart` | 新增 `titleBlacklist` 偏好（字符串列表，含归一化） |
| `lib/features/settings/author_blacklist.dart`（新增） | 设置 UI：内置项只读 + 用户项增删 + 恢复默认 |
| `lib/features/settings/explore_settings.dart` | 挂载入口 |
| `assets/translation.json` | 9 个新 key，zh_CN 与 zh_TW 均已补 |
| `test/features/comic_source/source_author_rules_test.dart` | 样本、增删立即生效、空表回退、归一化 |
| `test/features/settings/author_blacklist_settings_test.dart`（新增） | 设置层归一化与持久化 |

## 4. 命令与计数

- `fvm flutter analyze --fatal-infos --fatal-warnings` → **0 项**
- `test/features/comic_source` + `test/features/settings` → **893 通过 / 16 跳过 / 0 失败**
- 9 个新词条逐一核对：zh_CN 与 zh_TW 均存在
- `git diff --check` 干净；`pubspec.lock` 零差异

## 5. 局限

- 黑名单是**全局一份**，不按来源区分；不同站点词表冲突时会互相影响（如需按来源维护另立 change）。
- 只做整词比较（归一化后），不支持正则或前缀匹配——这是刻意的保守选择。
- 解析函数现在会读取全局设置；若在 appdata 初始化前被调用需确认安全（当前调用点都在源解析完成后）。
- 实机验收（添加「遊戲CG」后搜索该样本、删除后回退、重启保持）待 owner 按 5.1/5.2 执行。
