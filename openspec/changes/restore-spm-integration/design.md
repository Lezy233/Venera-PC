# Design

## Context

| 项 | 当前取值 |
|---|---|
| 当前基线 | 路径 A：`pubspec.yaml` 的 `flutter.config.enable-swift-package-manager: false`；`4667dce` 的 pbxproj(+22)/xcscheme(+19) SPM 集成已回退；CocoaPods 1.17.0 解析，`Podfile.lock` 的 trunk 依赖仅 `OrderedSet 6.0.3` 与 `sqlite3 3.52.0` |
| entitlements | debug/profile `app-sandbox=false`；Release `true` |
| 环境 | VSCode 内置终端 probe=0（非受限，主验收环境）；WorkBuddy 内置终端 probe=71（受限）；CI `macos-15` 未实机 probe |
| 规划输入 | `archive/2026-11-29-restore-spm-dependency-strategy/` 下 `decision-record.md` 与 `implementation-contract.md`（§A–§G） |
| owner 决策 | 路径 B（回归 SPM 为长期方向）；D3 四条触发条件确认原表述 |
| 触发条件 | 条件 1/2/3 否；条件 4 部分满足（owner 侧成立、CI 侧待补测）→ 整体未成立 |

## Goals

- 把归档规划工件转成可执行的实施任务清单与契约替换，同时保持当前已验证可用的 CocoaPods 基线。
- 保证正式 specs 在本 change 归档后不出现「关闭 SPM」与「启用 SPM」并存。
- 预先冻结验收下限，防止实施时临时放宽标准或静默改配置。

## Non-Goals

- 不实施工程改造、不排期、不构建/GUI 验收。
- 不解决外层 Seatbelt 沙盒本身，不改变 Release 构建与发布产物校验流程。
- 不修改已归档 change 的工件。

## Decisions

### D1 — 立项与实施分离，排期须 owner 确认

本 change 立项阶段 tasks **全部保持未勾选**。实施启动前 MUST 同时满足：① D3 任一触发条件成立（须 owner 判定；条件 4 需 CI `macos-15` 实机 probe 补齐）；② owner 明确确认排期；③ 非受限终端（VSCode 内置，probe=0）登记为验收环境。MUST NOT 由单次构建失败、probe 成功或本地配置漂移隐式触发。

理由：正式 spec `distribution/dependency-strategy-governance` Requirement 1 规定书面决策记录是回归 SPM 的唯一触发依据。

### D2 — 契约替换采用 MODIFIED delta，覆盖两个 Requirement

对 `distribution/macos-debug-build-environment` 提交 MODIFIED delta，替换两个 Requirement：

1. 「macOS 构建不依赖 Swift Package Manager 解析」→ 启用 SwiftPM、保留 CocoaPods 回退、允许 `xcodebuild -resolvePackageDependencies`；
2. 「debug/profile 应用可在嵌套沙盒宿主下启动」→ 在**非受限终端**验证启动成功；受限宿主失败属已知环境限制，须显式记录；`app-sandbox` 取值由独立评估项决定。

其余两个 Requirement（Release 沙盒与锁文件约束、静态分析基线保持）**不变**。理由：仅替换 #1 会留下「受限宿主下 MUST 启动成功」与「受限失败属已知环境限制」互相矛盾的声明。

### D3 — 验证清单冻结，直接继承 implementation-contract §C

C1–C15 为本 change 的验收下限；实施阶段只能在 owner 同意下增补，MUST NOT 删减或降低判定。每次验证 MUST 记录终端类型 + probe 退出码。验证结果 MUST 区分「非受限终端通过」与「受限终端受限」两类环境。

### D4 — App Sandbox 与 SPM 正交，单列评估

`DebugProfile.entitlements` 的 `app-sandbox` 是否恢复 `true` 须在非受限终端单独评估，MUST NOT 与 A1–A3 捆绑提交，MUST NOT 被 C2–C4 的构建/启动通过项替代。Release `true` 始终不变。

### D5 — 锁文件与环境补丁边界

`pubspec.lock` MUST 零差异；`macos/Podfile.lock` 变更 MUST 限于 `FlutterMacOS` SPEC CHECKSUM 单行刷新；`pdfrx_engine-0.4.5` pub-cache 热补丁不入库，MUST NOT 误判为依赖策略问题。

## Risks / Trade-offs

- **触发时点不确定**：Flutter 官方一手来源未给出移除关闭开关的具体版本（只有 "in the future" / "eventually"）；3.50.0 仅新增「SwiftPM disabled 时警告」，不构成硬触发。
- **只读期限不构成压力**：CocoaPods 2026-12-02 只读仅停止接收新 Podspec，已发布版本仍可解析、构建不失效；提前回归反而引入风险。
- **插件 SPM 支持缺口**：23 个 macOS 插件中 10 个仅随包发布 podspec，SPM 路径下是自动转换还是回退 CocoaPods 须实测（C11）。
- **环境差异**：受限宿主（WorkBuddy 内置终端 71）与验收环境（VSCode 内置 0）并存，结果不可比，须逐次登记。
- **既有债务**：S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机证据仍待补，C15 明确不得计为通过。

## Migration Plan（立项阶段不执行）

1. owner 判定触发条件并确认排期（tasks 5.x）。
2. 按 tasks 1.x 执行 A1–A9 改动集合；按 tasks 2.x 完成 §E 独立评估。
3. 按 tasks 3.x 执行 C1–C15 验证清单；在 `delivery.md` 单列受限宿主失败与处置（tasks 4.x）。
4. 复核 MODIFIED delta 与正式 specs 无矛盾后，由 owner 验收并授权归档。
5. 回滚方式见 `implementation-contract.md` §B（9 步）。

## Open Questions

- CI `macos-15` 的实机 probe 退出码（D3 条件 4 的最后缺口）。
- Flutter 何时发布真正移除 `enable-swift-package-manager: false` 的版本（无官方时间表）。
- 10 个仅 podspec 插件在启用 SwiftPM 后的实际解析行为。
