# Design

## Context

2026-11-29 归档的 `macos-debug-run-sandbox-recovery` 已把 macOS 插件依赖解析从 Swift Package Manager 切回 CocoaPods：

| 现状 | 取值 |
|---|---|
| `pubspec.yaml` | `flutter.config.enable-swift-package-manager: false`（Flutter 官方项目级开关） |
| Xcode 工程 | pbxproj 与 scheme 中 `4667dce` 引入的 SPM 引用已回退，`VeneraPC.app` 产品名保留 |
| 锁文件 | `pubspec.lock` 零差异；`macos/Podfile.lock` 仅 `FlutterMacOS` checksum 单行刷新 |
| entitlements | debug/profile `app-sandbox=false`；Release 保持 `true` |
| 验证 | `fvm flutter build macos --debug` 与 `fvm flutter run -d macos` 均通过；`flutter analyze --fatal-infos --fatal-warnings` 0 项 |

该基线在「已存在外层 Seatbelt 沙盒」的终端中可用，但它是一个**工程取舍**，不是长期依赖策略：Flutter 官方方向是 SPM，且 CocoaPods trunk registry 有明确的只读时点。本 change 的目标是把取舍变成可追溯的决策，而不是立刻推翻它。

## Goals

- 保留 SPM 作为长期方向，同时不牺牲当前已验证可用的 debug 构建与启动。
- 把「何时回归 SPM」从模糊判断变成 owner 可拍板的硬触发条件。
- 预先固定回归 SPM 的验证清单与回滚方式，避免实施时临时放宽验收标准。
- 明确受限宿主沙盒的处置边界，防止以静默改配置的方式掩盖环境差异。

## Non-Goals

- 不实施任何工程改造，不恢复 SPM 集成，不改动现有代码与 Xcode 工程文件。
- 不解决外层沙盒本身，不改变 Release 构建与发布产物校验流程。
- 不制定插件版本升级或 Swift Package 定义补写计划。

## Decisions

### D1 — 当前基线冻结，规划与实施分离

本 change 期间 `pubspec.yaml` 的 `enable-swift-package-manager: false` 与已回退的 Xcode 工程 MUST 保持不变。回归 SPM 的工程改造另立实施 change，其 tasks 以本 change 产出的决策记录与验证清单为输入。

理由：归档后的正式 spec `distribution/macos-debug-build-environment` 已把「关闭 SPM」写成 SHALL 要求；若在本 change 内同时声明相反的 ADDED/MODIFIED 契约，会形成未实现的冲突声明，违反项目「不合入未实现 delta」的惯例。

### D2 — 三条候选路径与取舍

| 路径 | 做法 | 优点 | 风险 / 成本 |
|---|---|---|---|
| A. 维持 CocoaPods | 保持现基线，仅在必要时刷新 `Podfile.lock` | 零迁移成本；受限宿主可用；当前已验证 | trunk registry 只读后新版本/新插件无法发布解析；Flutter 未来可能移除关闭开关，升级受阻 |
| B. 回归 SPM（长期方向） | 移除项目级关闭开关、恢复 `4667dce` 的 pbxproj/scheme 集成，插件经 `FlutterGeneratedPluginSwiftPackage` 解析 | 与 Flutter 官方方向一致；摆脱 CocoaPods 生命周期 | 受限宿主终端重新出现 `sandbox-exec` 失败与 debug App Sandbox 崩溃；普通终端需独立验证；需评估每个插件的 SPM 支持 |
| C. 按环境双轨 | 本地/CI 用 SPM，受限宿主用条件配置切回 CocoaPods | 兼顾两者 | 两套工程状态与锁文件，配置漂移风险高；Flutter 无官方支持的环境级开关；维护成本最高，**不推荐** |

当前推荐：**A 作为短期基线，B 作为已立项的长期目标**，由 D3 的触发条件决定切换时点；C 仅在 owner 明确要求且接受维护成本时才重新评估。

### D3 — 回归 SPM 的硬触发条件

满足任一条件即 SHALL 启动实施 change 的排期（须 owner 确认，不得由单次构建失败隐式触发）：

1. Flutter 升级到不再允许 `enable-swift-package-manager: false` 的版本；
2. CocoaPods 解析在干净 clone / CI 上实际失败（区别于「registry 只读」这一预告）；
3. 新增或升级的插件只提供 Swift Package 定义，CocoaPods 无法解析；
4. owner 的日常开发与 CI 全部迁移到非受限终端/runner，宿主沙盒不再是验收约束。

在触发条件成立前，路径 A MUST 保持；触发后由实施 change 同时对 `distribution/macos-debug-build-environment` 提交 MODIFIED delta，替换其「SHALL 关闭 SPM」要求，避免正式 specs 出现互相矛盾的两份约束。

### D4 — 受限宿主的处置显式化

回归 SPM 后，受限宿主的失败属**已知环境限制**，不是回归缺陷。项目 SHALL 在决策记录中给出显式处置（例如：开发统一在非受限终端执行、CI 使用非沙盒 runner、或提供文档化的环境检查命令），MUST NOT 以自动/静默切换配置的方式掩盖，也不得以「构建通过」替代对失败原因的说明。

另需注意：`DebugProfile.entitlements` 的 App Sandbox 关闭与 SPM **相互正交**——即使 SPM 回归，运行阶段的嵌套沙盒崩溃仍会独立复现，实施 change 必须单独评估，不能假定恢复 SPM 即可一并解决。

### D5 — 锁文件与环境补丁的边界

`pubspec.lock` MUST 保持零差异（项目铁律）；`macos/Podfile.lock` 的变更仅限构建引起的 checksum 刷新。`pdfrx_engine-0.4.5` 的 pub-cache 热补丁位于用户缓存、不入库，缓存清理后需重打，回归 SPM 时 MUST NOT 将其误当作依赖策略问题。

## Risks / Trade-offs

- **期限风险**：CocoaPods registry 只读时点（2026-12-02）距本次立项仅 3 天；其对「已发布版本仍可解析、仅不再接受新推送」的确切影响需按 tasks 1.1 核对，不宜仅凭预告推断构建会立即失效。
- **验证覆盖风险**：S1 的 macOS ⌘Q 实机与 S2 的 Windows 顶栏实机证据仍待补；回归 SPM 的验收清单不能把这些既有债务当作已通过项。
- **环境差异风险**：本机 WorkBuddy 内置终端存在外层沙盒，普通终端未复核；回归 SPM 的验证 MUST 同时记录执行环境，否则结果不可比。
- **契约冲突风险**：D1 保证本 change 不改现行正式 spec；若未来实施 change 忘记提交 MODIFIED delta，正式 specs 会同时存在「关闭 SPM」与「启用 SPM」的约束，须在验收清单中设检查项。

## Migration Plan（供后续实施 change 使用，本 change 不执行）

1. 按 tasks 产出的决策记录确认触发条件与目标路径。
2. 另立实施 change，包含：`pubspec.yaml` 开关移除、pbxproj/scheme SPM 集成恢复、`distribution/macos-debug-build-environment` 的 MODIFIED delta、以及必要的锁文件刷新。
3. 在**非受限终端**执行验证清单：debug build / `flutter run -d macos` / Release 构建与发布产物校验 / `git diff pubspec.lock` / `flutter analyze --fatal-infos --fatal-warnings` / 数据目录隔离。
4. 在**受限终端**单独记录预期失败与处置，明确写入交付说明。
5. 保留回滚方式（`git revert` 实施 change 的提交 + 恢复 `enable-swift-package-manager: false`），并在交付说明中给出。

## Open Questions

- CocoaPods trunk 只读后，`macos/Podfile.lock` 中已锁定版本的解析是否持续可用？需查官方公告原文（tasks 1.1）。
- Flutter 哪个版本起移除关闭 SPM 的开关？升级计划是否已有排期（tasks 1.1）。
- owner 的日常开发终端与 CI runner 是否均非受限环境（tasks 1.3）。
