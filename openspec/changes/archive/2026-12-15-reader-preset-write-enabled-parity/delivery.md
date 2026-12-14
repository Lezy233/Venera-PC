# 交付说明

## 1. 问题与纠正

原登记为「7 个 preset 键里 5 个受影响」。实施时逐条核对后**纠正**：`readerPresetPreferences` 共 19 个键，除 `readerMode` 的读侧走专门 override 路径外，其余 **18 个**在 comic `enabled=false` 时经 preset 写入都会被读侧 `enabled` 门挡住。原「5/7」计数与代码实际路径不符。

## 2. 根因

`writeRaw` 在写入 preset 时提前 return，**绕过目标层的 `enabled=true`**；读侧 `enabled` 判定却照常生效。于是「写入成功、读取被挡」，表现为「某些阅读设置选了不生效」。

## 3. 改动

- `lib/foundation/reader_preference_store.dart`（+14）：preset 写入成功后，按 scope 为 `device` 或 `comic` 维护目标层 `enabled=true`（跳过 `enabled` 自身）；`global` / `active` 与普通写入路径保持一致。
- 新增 `test/features/settings/reader_preset_write_enabled_parity_test.dart`：1 条经 `_setPreference` 的 widget 回归 + 6 条参数化读回（`reverseTapToTurnPages`、`enableDoubleTapToZoom`、`enablePageAnimation`、`showSingleImageOnFirstPage`、`readerSideMargin`、`limitImageWidth`）。

## 4. 先红后绿

- 修复前：新增用例失败（读回值与写入值不一致）。
- 修复后：同用例通过。

## 5. 命令与计数

- `fvm flutter analyze --fatal-infos --fatal-warnings` → 0 项
- `test/features/settings|reader|favorites|search` → 1920 通过 / 23 跳过 / 0 失败
- 全量 `tool/test.sh` → 5934 通过 / 150 跳过 / 0 失败
- `git diff --check` 干净；`pubspec.lock` 零差异

## 6. 局限

- 自动化覆盖 6 个代表性键，其余 12 个同走一条写入路径，未逐一枚举。
- 实机表现（选中方案改设置后重开面板、切回默认方案不串值）待 owner 按 5.1/5.2 验收。
