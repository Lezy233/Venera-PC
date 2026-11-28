# 归档说明：restore-spm-dependency-strategy

> 归档时间：2026-11-29 04:41（GMT+8）
> 授权：owner 指令「先执行 archive，把归档目录补上」
> 命令：`npx @fission-ai/openspec archive restore-spm-dependency-strategy --yes --json`
> 归档路径：`openspec/changes/archive/2026-11-29-restore-spm-dependency-strategy/`
> 合入正式 specs：`openspec/specs/distribution/dependency-strategy-governance/spec.md`（4 个 Requirement；CLI 输出 added=4 / modified=0 / removed=0 / renamed=0）

## 1. 归档结果

| 项 | 归档前 | 归档后 |
|---|---|---|
| 归档目录 | 31 | **32** |
| 正式 `openspec/specs/` spec 文件 | 33 | **34** |
| 活动 change | 1 | **0** |

归档前 `validate --specs --strict` → 33 passed / 0 failed；归档后 → **34 passed / 0 failed**。`git diff --check` 通过。

## 2. 完成的规划工作（8 项）

- **1.1 一手来源查证**：CocoaPods 只读公告（https://blog.cocoapods.org/CocoaPods-Specs-Repo/ ，2024-11-30 发布、2025-05 更新）、Flutter "disabling SwiftPM won't be allowed in the future"（https://docs.flutter.dev/packages-and-plugins/swift-package-manager/for-app-developers#how-to-turn-off-swift-package-manager ）、官方博客（2026-04-30）、Flutter 3.50.0 release notes。结论：2026-12-02 只读**仅停止接收新 Podspec**，已发布版本仍可解析、构建不失效；官方**未给出**移除关闭开关的具体目标版本。
- **1.2 依赖盘点**：`Podfile.lock` 的 trunk 依赖仅 `OrderedSet 6.0.3` 与 `sqlite3 3.52.0`；23 个 macOS 插件 = 13 双支持 / 10 仅 podspec / 0 仅 Swift Package；`macos/` 下 SPM 标识 0 命中，`4667dce` 的 41 行集成已回退。
- **1.3 环境矩阵**：WorkBuddy 内置终端 `exit=71`（有外层 Seatbelt 沙盒）、VSCode 内置终端 `exit=0`（owner 04:31 回报）、CI `macos-15` 配置层面未见沙盒注入但未实机 probe。外层沙盒为 WorkBuddy 会话特有，非系统全局。
- **2.1 / 2.2 owner 决策**：路径 **B（回归 SPM 为长期方向）**、触发条件**确认**原表述。
- **2.3 / 3.1 / 3.2**：A1–A9 改动集合与 9 步回滚、C1–C15 冻结验证清单、受限宿主显式处置与 `DebugProfile.entitlements` 独立评估。

工件：`decision-record.md`（决策记录）、`implementation-contract.md`（实施契约）、proposal / design / tasks / spec delta。三者之间的关系见 `decision-record.md` §7。

## 3. 未勾选项与偏差（如实登记）

| 任务 | 状态 | 原因 |
|---|---|---|
| 3.3 另立实施 change（proposal/design/spec delta/tasks） | **未勾选** | owner 04:41 明确「先执行 archive」，本项转由后续立项承接；`implementation-contract.md` §G 已声明其不授权工程改动 |
| 4.1 归档前核对 tasks 全部勾选 + 三文件同步 | **未勾选** | 三文件同步与 validate 已完成，但「tasks 全部勾选」因 3.3 遗留未达成，故不冒称完成 |
| 4.2 归档并合入 delta | **已勾选** | 本次 archive 执行完成 |

归档时 tasks = **9/11**（1.1–3.2 的 8 项 + 4.2）。未勾选项均为流程遗留，**不涉及未实现的工程契约**：delta 的 4 个 Requirement 已由 `decision-record.md` 与 `implementation-contract.md` 完整落地，不含「立即启用 SPM」之类未实现声明；合入正式 specs 不会与现行基线冲突。

## 4. 生效约束（归档后仍成立）

- 当前基线仍为路径 **A（CocoaPods）**：按 design.md D3，四条触发条件仍未完全满足（条件 4 仅 owner 侧成立、CI 侧待补测），不得由单次 probe 成功或构建失败隐式触发实施 change 排期。
- `pubspec.yaml` 的 `enable-swift-package-manager: false`、`pubspec.lock` 零差异、`macos/Podfile.lock` 仅 checksum 刷新、`Release.entitlements` 的 App Sandbox=`true` 仍为生效约束（正式 spec Requirement 3）。
- 未来实施 change MUST 同时提交对 `distribution/macos-debug-build-environment` 的 MODIFIED delta，替换其「SHALL 关闭 SPM」要求（正式 spec Requirement 2），MUST NOT 在正式 specs 留下互相矛盾的两份约束。
- 受限宿主失败须显式记录处置、区分「非受限终端通过」与「受限终端受限」（正式 spec Requirement 4）。
- S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机证据仍为既有债务，不得计为已通过。

## 5. 门禁与授权

- `pubspec.yaml` / `pubspec.lock` / `macos/` **零差异**；`git diff --check` 通过；未恢复 SPM 集成，未执行任何构建、GUI 或实机验收。
- 本次**授权归档，未授权提交与 push**：归档产生的目录移动、新增正式 spec、`AGENTS.md` §4 / `BACKLOG.md` / `ROADMAP.md` 三文件同步均仍在工作区，尚未 `git add` / `commit`。
- 后续动作（另立实施 change、CI probe 补测、条件 4 判定与排期）均须 owner 另行指令。
