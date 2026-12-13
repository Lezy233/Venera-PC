# Tasks

> 环境：`export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897`，Flutter 用 fvm 3.47.7。
> 分支：所有改动只在 `dev` 上做，不 merge / 不 rebase / 不 push。

## 1. 复现与定位

- [x] 1.1 根因定位：侧栏（`SideBarRoute`）压栈 → reader binding `active=false` → `imageWork.holdForExit()` → `ImageWork.start()` 返回 null → `saveSetting` 静默 `return false`。证据与行号见 design §1。（2026-12-13 只读调查，owner 复现确认）
- [ ] 1.2 写一条失败用例把现状钉死：在 held work 下写一条 reader 偏好，断言当前实现下**不落盘**（红）。验收点：该用例在修复前必须失败，作为「修好了」的唯一判据。
- [ ] 1.3 确认 `ImageWork` 的 hold 语义未被本 change 改变（不修改 `image_work.dart`）。验收点：该文件零差异。

## 2. 实现

- [ ] 2.1 `settings_panel.dart` 两处 `SettingsSaveScope` 改用不随 hold 失效的 work（或 null），快捷面板与「全部设置」一致。验收点：两处传同一个值。
- [ ] 2.2 保留 `SettingsSaveState` 的 pop guard：设置写入进行中不得被退出流程跳过。验收点：一条「写入中退出」用例。
- [ ] 2.3 静默失败改为可见反馈：`saveSetting` 在拒绝写入时给出提示（复用 `context.showMessage`）。验收点：handler 收到消息的断言；新文案两语言补齐（若新增）。

## 3. 测试

- [ ] 3.1 主回归（快捷面板）：held work 下写一条偏好 → 落盘 + 回显更新。
- [ ] 3.2 主回归（全部设置）：同路径第二条，断言两处行为一致。
- [ ] 3.3 负向：`acceptsSettingsChanges == false` 时给出可见提示，不静默。
- [ ] 3.4 保护回归：`quick_settings_panel_test`、`reader_presets_test`、`reader_settings_persistence_test`、`reader_skip_first_page_matrix_test` 全绿，零新增 skip。

## 4. 自检与交付

- [ ] 4.1 `fvm flutter analyze --fatal-infos --fatal-warnings` 0 项。
- [ ] 4.2 `git diff --check` 干净；`pubspec.*` 零差异；`image_work.dart` 零差异。
- [ ] 4.3 编写 `delivery.md`：证据链、方案取舍（A 未采用及原因）、改动文件、命令与计数、局限。

## 5. 真实入口验收（待 owner）

- [ ] 5.1 macOS 实机：阅读页 → 快捷设置 → 逐项改动（翻页模式、每屏页数、亮度、自动阅读等）→ 关闭再打开面板，值保持。
- [ ] 5.2 同一入口进入「全部设置」→ 改动「跳过首页」等项 → 返回再进入，值保持。
- [ ] 5.3 复查退出时序：设置改动后立刻关闭窗口，不出现丢值或卡住。
