# Proposal

## Why

`macos-debug-run-sandbox-recovery`（2026-11-29 归档）为恢复受限宿主下的 `fvm flutter run -d macos`，在 `pubspec.yaml` 声明了项目级 `enable-swift-package-manager: false`，并回退 `4667dce` 引入的 Xcode SPM 集成，使 macOS 插件依赖回到 CocoaPods 路径。该修复已端到端验证可用，但引入三条明确的长期约束：

- **CocoaPods registry 于 2026-12-02 变为只读**：当前已提交的 `macos/Podfile.lock` 短期可解析，但新增插件或版本升级时的依赖解析可能受阻。
- **Flutter 官方警告 "disabling SwiftPM won't be allowed in the future"**：升级 Flutter 前必须重新评估关闭 SPM 的可行性。
- **回归 SPM 会重现宿主沙盒故障**：在已存在外层 Seatbelt 沙盒的终端中，SwiftPM 解析包清单时二次调用 `sandbox-exec` 会触发 `sandbox_apply: Operation not permitted`；debug 应用的 App Sandbox 还会因 `SYSCALL_SET_USERLAND_PROFILE` 崩溃。二者分别由构建阶段与运行阶段观测到。

owner 于 2026-11-29 明确要求：保留 SPM 作为长期方向，另立 change 处理依赖策略。本 change 承担**决策与验收边界的规划**，不实施工程改造；当前可运行的 CocoaPods 基线 MUST 保持不变。

## What Changes

- 建立 macOS 插件依赖策略的书面决策记录：列明当前 CocoaPods 基线的适用边界、两条外部约束的来源与生效日期、以及回归 SPM 的硬触发条件。
- 给出三条候选路径（维持 CocoaPods / 回归 SPM / 按环境双轨切换）的成本与风险对照，由 owner 选定目标路径与回退方案。
- 定义回归 SPM 的验证清单与回滚方式，覆盖 debug 构建与启动、Release 构建与发布产物校验、`pubspec.lock` 零差异、静态分析基线、数据目录隔离不回退，以及受限宿主下 debug 启动失败的显式处置。
- 明确本 change 归档后，实际的 `pubspec.yaml` 与 Xcode 工程改造由后续实施 change 承担，避免把未实现的工程契约混入当前基线。

## Capabilities

### New Capabilities

- `distribution/dependency-strategy-governance`：macOS 插件依赖策略的决策记录、触发条件、验证边界与锁文件约束。

### Modified Capabilities

- 无。已合入正式 specs 的 `distribution/macos-debug-build-environment` 在本 change 期间 MUST 保持原样；活动 delta 不得与其「SHALL 关闭 SPM」的要求形成冲突声明。

## Impact

- 文档与流程：`openspec/BACKLOG.md`（SPM / ACC 条目）、`openspec/ROADMAP.md`（执行表 #25）、`AGENTS.md` §4 计数已登记本 change。
- 代码：无改动。不修改 `pubspec.yaml`、`pubspec.lock`、`macos/` 下任何文件、`lib/`、`assets/translation.json` 与任何测试。
- 依赖：CocoaPods 基线保持不变，不新增/升级插件，不执行 `pub upgrade/add`。
- 发布：Release 沙盒、bundle id 与发布产物校验流程不变。

## Out of Scope

- 不恢复 SPM 集成：不改 `flutter.config.enable-swift-package-manager`、pbxproj 的 package 引用、scheme 的 pre-action，不动 `DebugProfile.entitlements` 与 `Release.entitlements`。
- 不替换 CocoaPods 为其他包管理器，不为尚不支持 SPM 的插件补写 Swift Package 定义，不制定插件版本升级计划。
- 不解决宿主沙盒本身（属执行环境侧），不修改 CI runner 或本地终端配置。
- 不执行回归 SPM 的实现、构建、GUI 或实机验收；该工作由后续实施 change 承担。
