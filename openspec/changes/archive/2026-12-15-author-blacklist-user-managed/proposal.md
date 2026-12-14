# Proposal

## Why

`source-author-from-title` 的规则是「取标题开头第一个不在元数据黑名单里的括号组」。样本 `[遊戲CG][NEKOPARA After][有碼]` 里首组是**体裁**而非作品名，于是解析出 `遊戲CG` 当作者。owner 裁定：**跳过黑名单里的组**，且黑名单需要**用户可自己维护**——不同站点、不同发布组的词表差别太大，内置表不可能穷举。

## What Changes

- 作者解析 SHALL 跳过黑名单中的组（大小写与空白归一后比较），黑名单包含内置默认项与用户自定义项。
- 用户 SHALL 能在设置里查看、添加、删除黑名单词条，并可恢复默认；改动后无需重启即生效。
- 黑名单为空或全部命中时，行为回退到现有规则（取第一个候选），MUST NOT 直接返回 null。
- 新增用例覆盖：该样本解析出 `NEKOPARA After`；用户新增词条后立即生效；删除后恢复原行为；空表回退。

## Capabilities

### New Capabilities

- `comics/author-blacklist`: 规定作者解析黑名单的来源、匹配规则与用户维护入口。

### Modified Capabilities

- `comics/source-author-attribution`：解析规则由「内置黑名单」扩展为「内置 + 用户黑名单」。

## Impact

- 影响 `lib/features/comic_source/source_author_rules.dart`（解析）、设置页（新入口）、`appdata.settings`（新键）。
- 需要新翻译词条（设置项标题、添加/删除/重置按钮），必须同时补 zh_CN 与 zh_TW。
- 不改已有解析结果的其它场景；不改数据格式。

## Out of Scope

- 不做「按来源分别维护黑名单」（先全局一份，够用再说）。
- 不做正则/前缀匹配，只做归一后的整词比较。
- 不改收藏侧对作者名的展示与合并逻辑。
