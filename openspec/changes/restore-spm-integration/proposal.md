# Proposal

## Why

`restore-spm-dependency-strategy` 已于 2026-11-29 归档（HEAD `2e3b1a0`），完成 macOS 插件依赖策略的规划：一手来源核对、依赖盘点、环境矩阵、owner 拍板路径 B（回归 SPM 为长期方向）与触发条件确认，并产出 `openspec/changes/archive/2026-11-29-restore-spm-dependency-strategy/implementation-contract.md`（§A–§G：改动集合、回滚方式、C1–C15 冻结验证清单、受限宿主处置、App Sandbox 独立评估）。该归档 README §3 把 tasks 3.3「另立实施 change」登记为流程遗留，等待后续立项。

owner 于 2026-11-29 04:50 指令立项实施 change。本 change 承担**回归 SPM 的工程改造契约与实施任务清单**，把规划成果转成可执行的实施定义，但**不实施、不排期**：按 design.md D3 与正式 spec `distribution/dependency-strategy-governance` Requirement 1，四条硬触发条件当前仍未（完全）满足（条件 1/2/3 否，条件 4 仅 owner 侧成立、CI `macos-15` 未实机 probe），排期须 owner 单独确认，不得由单次构建失败或 probe 成功隐式触发。

## What Changes

- 以归档的 `implementation-contract.md` §A–§G 为唯一输入，把改动集合（A1–A9）、回滚方式（§B）、冻结验证清单（C1–C15）、受限宿主显式处置（§D）与 `DebugProfile.entitlements` 独立评估（§E）转写为本 change 的 tasks。
- 提交对 `distribution/macos-debug-build-environment` 的 **MODIFIED delta**，替换「SHALL 关闭 SPM」与「受限宿主下 MUST 启动成功」两项要求，避免归档后正式 specs 出现互相矛盾的两份约束（正式 spec `distribution/dependency-strategy-governance` Requirement 2）。
- 明确 Release 沙盒、`pubspec.lock` 零差异、静态分析基线、数据目录隔离与 S1/S2 既有实机债务不回退。
- 定义排期门槛：触发条件判定 + owner 确认 + 非受限终端验收环境登记。

## Capabilities

### New Capabilities

- 无。

### Modified Capabilities

- `distribution/macos-debug-build-environment`：把「项目 SHALL 关闭 SwiftPM、经由 CocoaPods 解析」替换为「项目 SHALL 启用 SwiftPM 并保留 CocoaPods 回退」；把「debug/profile 应用在嵌套沙盒宿主下 MUST 成功启动」替换为「在**非受限终端**完成验证，受限宿主失败属已知环境限制并须显式记录」。其余两个 Requirement（Release 沙盒与锁文件约束、静态分析基线保持）不变。

## Impact

- 代码：**立项阶段零改动**；实施阶段改动集合见 `implementation-contract.md` §A（A1–A9），含 `pubspec.yaml`、pbxproj/scheme、`macos/Podfile.lock` 的 checksum 刷新与正式 spec MODIFIED delta。
- 依赖：`pubspec.lock` MUST 零差异；不新增/升级插件，不执行 `pub upgrade/add`；保留 `macos/Podfile` 与 CocoaPods 回退路径。
- 发布：Release 沙盒、bundle id、发布产物校验流程不变。
- 文档：`openspec/ROADMAP.md` 登记 #26 与依赖；`AGENTS.md` §4、`openspec/BACKLOG.md` 同步活动 change 计数与状态。已归档 change 的工件保持原样，不回填 tasks 3.3 的勾选。

## Out of Scope

- 不实施任何工程改造：不动 `pubspec.yaml` / `pubspec.lock` / `macos/` 下任何文件，不恢复 SPM 集成，不执行构建、GUI 或实机验收。
- 不启动排期、不判定 D3 触发条件成立；不新增 CI workflow 步骤（CI probe 列为本 change 的验证项，待实施阶段补测）。
- 不为仅 podspec 的插件补写 Swift Package 定义，不制定插件版本升级计划，不解决外层宿主沙盒本身。
- 不修改已归档 `restore-spm-dependency-strategy` 的任何工件。
