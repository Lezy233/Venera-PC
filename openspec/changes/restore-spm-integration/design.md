# Design

## Context

| 项 | 当前取值 |
|---|---|
| 当前基线 | 路径 A：`pubspec.yaml` 的 `flutter.config.enable-swift-package-manager: false`；`4667dce` 的 pbxproj(+22)/xcscheme(+19) SPM 集成已回退；CocoaPods 1.17.0 解析，`Podfile.lock` 的 trunk 依赖仅 `OrderedSet 6.0.3` 与 `sqlite3 3.52.0` |
| entitlements | debug/profile `app-sandbox=false`；Release `true` |
| 环境 | VSCode 内置终端 probe=0（非受限，**主验收环境**）；WorkBuddy 内置终端 probe=71（受限，仅记录预期失败）；CI GitHub-hosted `macos-15` 实机 `probe_exit=0`（`build.yml` / `Build_MacOS`，run `46256407746`，2026-11-29；`analyze.yml` 的 `apple-directory-access` 按 owner 接受的同镜像结果复用）。一次性探针 step 已于 21:02 移除，证据留存于 tasks 5.1 与 Actions 日志 |
| 规划输入 | `archive/2026-11-29-restore-spm-dependency-strategy/` 下 `decision-record.md` 与 `implementation-contract.md`（§A–§G） |
| owner 决策 | 路径 B（回归 SPM 为长期方向）；D3 四条触发条件确认原表述；20:00 结论性确认条件 4「宿主沙盒不再是验收约束」；20:10 明确确认实施排期 |
| 触发条件 | 条件 1/2/3 否；**条件 4 成立**（owner 20:00 确认）→ D3「满足任一条件即 SHALL 启动实施 change 的排期」已触发；但正式 spec `distribution/dependency-strategy-governance` Requirement 3 规定实施 change 生效前 `enable-swift-package-manager: false` SHALL 保持，故工程基线仍为 A |
| 阶段状态 | 立项阶段结束、排期已确认、实施已完成（tasks **21/21**）；两轮实施（22:40 受限批次 + 23:20-23:45 非受限批次）后 C1–C15 全部通过；C12/C15 两条冻结判定经 owner 裁定按等价强度改写（见 D3）；提交已授权、**归档待 owner 验收** |

## Goals

- 把归档规划工件转成可执行的实施任务清单与契约替换，同时保持当前已验证可用的 CocoaPods 基线。
- 保证正式 specs 在本 change 归档后不出现「关闭 SPM」与「启用 SPM」并存。
- 预先冻结验收下限，防止实施时临时放宽标准或静默改配置。

## Non-Goals

- 立项阶段不实施工程改造、不排期、不构建/GUI 验收；**排期已于 2026-11-29 20:10 由 owner 明确确认，不再属于 Non-Goals**。实施阶段仍须 owner 单独授权并按 `implementation-contract.md` §G 派活，不得由排期确认、probe 成功或本地配置漂移隐式启动。
- 不解决外层 Seatbelt 沙盒本身，不改变 Release 构建与发布产物校验流程。
- 不修改已归档 change 的工件；不新增 CI 常驻探针步骤（一次性探针已完成使命并移除）。
- 不改写正式 specs；本 change 的 MODIFIED delta 仅在实施阶段归档时合入。

## Decisions

### D1 — 立项与实施分离，排期须 owner 确认

本 change 立项阶段 tasks **全部保持未勾选**（04:50 立项时 0/21）。实施启动前 MUST 同时满足：① D3 任一触发条件成立（须 owner 判定；条件 4 需 CI `macos-15` 实机 probe 补齐）；② owner 明确确认排期；③ 非受限终端（VSCode 内置，probe=0）登记为验收环境。MUST NOT 由单次构建失败、probe 成功或本地配置漂移隐式触发。

**阶段状态增补（2026-11-29 21:02；不改写上述规则）**：三项前置已全部满足——① 条件 4 于 20:00 成立（5.1 已勾选）；② 排期于 20:10 确认（5.2 已勾选）；③ 验收环境于 5.2 备注登记（VSCode 内置 0 / CI `macos-15` 0 / WorkBuddy 内置 71 受限对照）。当前 tasks 2/21。**实施仍须 owner 单独授权**，D1 的 MUST NOT 条款继续有效。

理由：正式 spec `distribution/dependency-strategy-governance` Requirement 1 规定书面决策记录是回归 SPM 的唯一触发依据。

### D2 — 契约替换采用 MODIFIED delta，覆盖两个 Requirement

对 `distribution/macos-debug-build-environment` 提交 MODIFIED delta，替换两个 Requirement：

1. 「macOS 构建不依赖 Swift Package Manager 解析」→ 启用 SwiftPM、保留 CocoaPods 回退、允许 `xcodebuild -resolvePackageDependencies`；
2. 「debug/profile 应用可在嵌套沙盒宿主下启动」→ 在**非受限终端**验证启动成功；受限宿主失败属已知环境限制，须显式记录；`app-sandbox` 取值由独立评估项决定。

其余两个 Requirement（Release 沙盒与锁文件约束、静态分析基线保持）**不变**。理由：仅替换 #1 会留下「受限宿主下 MUST 启动成功」与「受限失败属已知环境限制」互相矛盾的声明。

### D3 — 验证清单冻结，直接继承 implementation-contract §C

C1–C15 为本 change 的验收下限；实施阶段只能在 owner 同意下增补，MUST NOT 删减或降低判定。每次验证 MUST 记录终端类型 + probe 退出码。验证结果 MUST 区分「非受限终端通过」与「受限终端受限」两类环境。

**C15 判定改写（21:09 owner 裁定）**：C15 原文为「S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机证据仍标注『待补』，不得计为通过」；owner 21:02 实机验收两项通过，并于 21:09 明确裁定改写为**「已验收，回归 SPM 后 MUST NOT 使这两项功能失效」**，见 tasks 3.8。按本条规则，该改写属事实基础变更后的**等价强度**判定，未删减 C15 条目、未降低标准，且经 owner 明确同意；归档 `implementation-contract.md` §C 保留立项时原文（归档边界不回填），本改写构成对该条目的正式覆盖，实施阶段以本 change `tasks.md` 3.8 与本条为准。

**C12 判定改写（2026-11-29 深夜 owner 裁定，与 C15 同先例）**：C12 原文为「无 `swiftpm/` 残留；`Podfile.lock` 差异仅限 `FlutterMacOS` SPEC CHECKSUM」——该字面按基线 A 的「SPM 失败篡改」场景书写。实施实测（非受限终端，SPM 迁移成功）：`Podfile.lock` −106 行为 13 个已支持 SPM 插件被 Flutter 从 Pods 依赖图剪枝的设计性产物（10 个仅 podspec 插件经 `pod install` 回退 CocoaPods，A6 回退路径按设计工作），`macos/**/xcshareddata/swiftpm/`（含 `Package.resolved`）为 SPM 解析的正常存续状态而非失败残留。owner 裁定采纳**等价强度**改写：「SPM 解析失败时 MUST 无 `swiftpm/` 失败残留且 `Podfile.lock` 恢复零差异；SPM 迁移成功时 `Podfile.lock` 剪枝限于『已支持 SPM 的插件移除、回退插件保留』，`Package.resolved` 存续判为正常」；`Podfile.lock` 新状态随主提交入库，`swiftpm/` 保持未跟踪。未删减条目、未降低判定强度（失败场景的处置要求原样保留）。归档 §C 原文不回填，以 tasks 3.7 与本条为准。

### D4 — App Sandbox 与 SPM 正交，单列评估

`DebugProfile.entitlements` 的 `app-sandbox` 是否恢复 `true` 须在非受限终端单独评估，MUST NOT 与 A1–A3 捆绑提交，MUST NOT 被 C2–C4 的构建/启动通过项替代。Release `true` 始终不变。

### D5 — 锁文件与环境补丁边界

`pubspec.lock` MUST 零差异；`macos/Podfile.lock` 变更 MUST 限于 `FlutterMacOS` SPEC CHECKSUM 单行刷新；`pdfrx_engine-0.4.5` pub-cache 热补丁不入库，MUST NOT 误判为依赖策略问题。

## Risks / Trade-offs

- **触发时点不确定**：Flutter 官方一手来源未给出移除关闭开关的具体版本（只有 "in the future" / "eventually"）；3.50.0 仅新增「SwiftPM disabled 时警告」，不构成硬触发。
- **只读期限不构成压力**：CocoaPods 2026-12-02 只读仅停止接收新 Podspec，已发布版本仍可解析、构建不失效；提前回归反而引入风险。
- **插件 SPM 支持缺口**：23 个 macOS 插件中 10 个仅随包发布 podspec，SPM 路径下是自动转换还是回退 CocoaPods 须实测（C11）。
- **环境差异**：受限宿主（WorkBuddy 内置终端 71）与验收环境（VSCode 内置 0）并存，结果不可比，须逐次登记；CI `macos-15` 已实测 `probe_exit=0`，但证据来自一次性运行。
- **CI 证据时效性**：一次性探针 step 已移除，CI 侧非受限结论仅有 run `46256407746` 的历史日志；若 GitHub 镜像升级，实施阶段的 C1 环境登记 MUST 重新取证，不得沿用旧结论。
- **既有债务已结清（owner 21:02 实机验收）**：S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机验证通过，按 owner 结论采信、无截图入库（AGENTS.md §3 图片提交规则）。C15 已于 21:09 由 owner 裁定改写为等价强度的回归检查（见 D3）；实施阶段仍须复核这两项功能不因依赖策略变更而失效。

## Migration Plan（实施阶段，待 owner 授权执行）

1. ~~owner 判定触发条件并确认排期（tasks 5.x）~~ → **已完成**（5.1 / 5.2；20:00 / 20:10）。
2. 按 tasks 1.x 执行 A1–A9 改动集合；按 tasks 2.x 完成 §E 独立评估。
3. 按 tasks 3.x 执行 C1–C15 验证清单；在 `delivery.md` 单列受限宿主失败与处置（tasks 4.x）。
4. 复核 MODIFIED delta 与正式 specs 无矛盾后，由 owner 验收并授权归档。
5. 回滚方式见 `implementation-contract.md` §B（9 步）。

## Open Questions

- ~~CI `macos-15` 的实机 probe 退出码~~ → **已解答**：`probe_exit=0`（run `46256407746`，`Build_MacOS`，2026-11-29）；探针 step 已移除。
- ~~C15 冻结判定的改写~~ → **已裁定（21:09）**：C15 与 tasks 3.8 已改写为「已验收，回归 SPM 后不得失效」（D3）；归档 §C 原文按边界不回填。
- Flutter 何时发布真正移除 `enable-swift-package-manager: false` 的版本（无官方时间表）。
- 10 个仅 podspec 插件在启用 SwiftPM 后的实际解析行为。
