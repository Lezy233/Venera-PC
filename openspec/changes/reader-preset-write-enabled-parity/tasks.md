# Tasks

## 1. 复现

- [ ] 1.1 写一条**当前必然失败**的用例：选中阅读方案后，经 `_setPreference` 写一条受影响的 preset 键，随后用同一个 store 读回，断言等于写入值。先跑并记录失败输出（红）。
- [ ] 1.2 记录 7 个 preset 键里哪 5 个受影响，逐条列出并说明依据（写侧提前 return 的行号 + 读侧 `enabled` 门的行号）。

## 2. 实现

- [ ] 2.1 修 `writeRaw`：写入 preset 时一并维护目标层 `enabled`，与普通写入路径一致。
- [ ] 2.2 复核读侧 `enabled` 判定，确保「能写就能读」，不加新的特例分支。
- [ ] 2.3 不改 `ReaderPresetStore` 的层级顺序与 `capture()` 语义。

## 3. 测试

- [ ] 3.1 1.1 的用例转绿。
- [ ] 3.2 受影响的多条键参数化覆盖（至少 5 条）。
- [ ] 3.3 保护回归：`test/features/settings`、`test/features/reader` 全绿，零新增 skip。

## 4. 自检与交付

- [ ] 4.1 `fvm flutter analyze --fatal-infos --fatal-warnings` 0 项。
- [ ] 4.2 `git diff --check` 干净；`pubspec.lock` 零差异。
- [ ] 4.3 `delivery.md`：红→绿两次计数、受影响键清单、改动面、局限。

## 5. 实机验收（待 owner）

- [ ] 5.1 选中一套阅读方案，修改受影响的设置项，关闭再打开面板，值保持。
- [ ] 5.2 切回默认方案，确认漫画级覆盖没有被方案值污染。
