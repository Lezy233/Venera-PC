# Proposal

## Why

`reader-settings-save-under-popup` 的只读调查留下一笔未处理的次级不对称（该 change 的 Out of Scope）：

- 写侧：选中阅读方案时，`appdata.dart:841` 附近的 `writeRaw` 提前 return，**绕过 comic 层的 `enabled=true`**；
- 读侧：`appdata.dart:1014-1019` 被 `enabled` 门挡住。

结果是 7 个 preset 键里有 5 个「写进去了但读不回来」。表现是「某些阅读设置选了不生效」，尤其在同时存在方案与漫画级覆盖时。

## What Changes

- 写入 preset 时 SHALL 与普通写入一致地维护目标层的 `enabled` 标记，MUST NOT 绕过。
- 读取 SHALL 与写入使用同一套层的可用性判定：能写进去的层，必须能读回来。
- 新增回归测试：在「选中方案 + comic 作用域」下写一条 preset 键，随后读回必须等于写入值；对受影响的多条键做参数化覆盖。

## Capabilities

### New Capabilities

- `reader/preset-write-parity`: 规定 preset 写入与读取的可用性一致。

### Modified Capabilities

无。

## Impact

- 影响 `lib/foundation/appdata.dart` 的 `writeRaw` / `enabled` 判定，可能牵动所有 reader 偏好读写。
- 不改数据格式；不改 preset 的层级顺序（preset 叠加在 comic 之上）。
- 风险：`enabled` 语义被多处依赖，改动需一次全量 `reader` + `settings` 测试确认。

## Out of Scope

- 不改 UI 与文案。
- 不处理「方案切换后旧值残留」等产品策略问题。
