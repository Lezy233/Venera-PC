# Tasks

## 1. 事实核对与期限确认

- [ ] 1.1 查证 CocoaPods trunk registry 只读时点（2026-12-02）的官方公告原文，明确「已发布版本仍可解析 / 不再接受新推送」的确切影响，以及 Flutter 官方 "disabling SwiftPM won't be allowed in the future" 的出处与目标版本；记录来源 URL 与查证日期。
- [ ] 1.2 盘点当前 macOS 插件依赖清单与解析路径：`macos/Podfile`、`macos/Podfile.lock`、已回退的 `FlutterGeneratedPluginSwiftPackage` 引用、`pubspec.yaml` 中的 macOS 插件；标出仅提供 CocoaPods 或仅提供 Swift Package 定义的插件。
- [ ] 1.3 建立环境矩阵：owner 日常终端、WorkBuddy 内置终端、CI runner 是否带外层 Seatbelt 沙盒；以 `sandbox-exec -p '(version 1)(allow default)' /usr/bin/true` 的退出码作为判定依据，记录每类环境中 debug build / run 的可用性。

## 2. 触发条件与目标路径决策

- [ ] 2.1 把 design.md D3 的四条硬触发条件逐条落到可判定的事实（Flutter 版本、CocoaPods 实际解析结果、插件 SPM 支持、终端环境），标注当前是否满足，由 owner 确认或修订。
- [ ] 2.2 输出 A/B/C 三条路径的成本与风险对照（含回滚成本），由 owner 选定目标路径；若选 C，须单独说明如何避免两套工程状态漂移。
- [ ] 2.3 明确未来实施 change 的改动集合与回滚方式：`pubspec.yaml` 开关、pbxproj/scheme SPM 集成、`distribution/macos-debug-build-environment` 的 MODIFIED delta、可能的 Podfile.lock 刷新，以及 `git revert` 后的恢复步骤。

## 3. 验证清单与实施 change 立项

- [ ] 3.1 冻结回归 SPM 的验证清单：非受限终端 `fvm flutter build macos --debug`、`fvm flutter run -d macos`、Release 构建与发布产物校验、`git diff pubspec.lock` 为空、`flutter analyze --fatal-infos --fatal-warnings` 0 项、启动日志 `dataPath` 仍带 `dev`、S1/S2 既有实机验收债务不被误标为通过。
- [ ] 3.2 定义受限宿主下 debug 启动失败的显式处置与文档位置，禁止自动/静默切换配置；单列 `DebugProfile.entitlements` 的独立评估项（SPM 与 App Sandbox 正交）。
- [ ] 3.3 据决策记录另立实施 change（proposal/design/spec delta/tasks），本 change 保持规划型；在 ROADMAP 登记其编号与依赖，不改本 change 的归档边界。

## 4. 工件与同步

- [ ] 4.1 归档前核对 tasks 全部勾选、delta spec 与正式 specs 无冲突、`openspec validate` 通过，并同步 `AGENTS.md` §4、`openspec/BACKLOG.md`、`openspec/ROADMAP.md` 的计数与状态。
- [ ] 4.2 由 owner 验收决策记录与目标路径后归档本 change，并将 `distribution/dependency-strategy-governance` 合入正式 specs。

## Workflow follow-up

- 本 change 为规划型，不含实现代码、不执行构建或 GUI 验收；任何工程改动 MUST 由后续实施 change 承担。
- owner 宜在 CocoaPods registry 只读时点（2026-12-02）前完成 1.1 与 2.1 的拍板，避免依赖解析问题在未经核对的情况下发生。
- 归档与提交须由 owner 单独授权；本 change 建立时不执行 `openspec archive`。
