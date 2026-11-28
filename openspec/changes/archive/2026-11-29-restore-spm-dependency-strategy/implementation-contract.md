# 实施契约：回归 Swift Package Manager

> 所属 change：`restore-spm-dependency-strategy`（规划型，tasks 2.3 / 3.1 / 3.2 产出）
> 编制日期：2026-11-29（GMT+8）
> 编制角色：规划者（architect）
> 用途：作为**后续实施 change 的冻结输入**。实施 change 在改动 `pubspec.yaml` 之前 MUST 完整继承本契约，不得删减验证项或降低判定标准（spec Requirement 2）。
> 前置：owner 已选定路径 B（长期方向）并确认 D3 四条触发条件；当前四条触发条件仍未（完全）成立，本契约**不授权**任何工程改动。
> 边界：本文件为规划工件。不改 `pubspec.yaml` / `pubspec.lock` / `macos/`，不恢复 SPM 集成，不执行 `openspec archive`；提交与归档待 owner 单独授权。

---

## A. 改动集合（tasks 2.3）

当前基线（2026-11-29 核对）：`flutter: 3.47.7`；`enable-swift-package-manager: false`；`4667dce` 的 pbxproj(+22)/xcscheme(+19) SPM 集成已回退；`macos/Podfile.lock` 为 COCOAPODS 1.17.0、trunk 依赖仅 `OrderedSet 6.0.3` 与 `sqlite3 3.52.0`；debug/profile `app-sandbox=false`，Release `true`。

| # | 文件 / 工件 | 实施 change 的目标改动 | 约束 |
|---|---|---|---|
| A1 | `pubspec.yaml` | 移除 `flutter: config: enable-swift-package-manager: false`（第 99–101 行），回到 Flutter 3.44+ 默认启用 SwiftPM；若需显式化可设 `true`，**推荐直接移除** | 不新增/升级任何依赖；禁止 `flutter pub upgrade/add`；`pubspec.lock` MUST 零差异 |
| A2 | `macos/Runner.xcodeproj/project.pbxproj` | 恢复 `4667dce` 引入的 `FlutterGeneratedPluginSwiftPackage` package 引用与 target dependency | 保留 `3ba1b0a` rebrand 的 `VeneraPC.app` 产品名；三方合并冲突须手工解决、不留冲突标记 |
| A3 | `macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme` | 恢复 `Run Prepare Flutter Framework Script` 的 Build pre-action | 同 A2；与 pbxproj 一并核对 |
| A4 | `macos/Runner/DebugProfile.entitlements` | **不预设改动**，按 §E 独立评估后决定 | MUST NOT 与 A1–A3 捆绑提交 |
| A5 | `macos/Runner/Release.entitlements` | **零 diff** | `com.apple.security.app-sandbox=true` MUST 保持（spec Requirement 3） |
| A6 | `macos/Podfile`、`macos/Podfile.lock` | **保留** Podfile 与 CocoaPods 回退路径（官方明确「不支持 SPM 的依赖回退 CocoaPods」）；Podfile.lock 仅允许构建引起的 `FlutterMacOS` SPEC CHECKSUM 刷新 | 不做 `pod deintegrate`、不移除 CocoaPods 集成；SPM 集成失败曾致 Podfile.lock -107 行篡改并残留 `swiftpm/`，须 `git checkout -- macos/Podfile.lock` 恢复并删除残留目录 |
| A7 | `openspec/specs/distribution/macos-debug-build-environment/spec.md`（正式 spec） | 提交 **MODIFIED delta**，替换其「SHALL 关闭 SPM」要求 | design D1/D3、spec Requirement 2；否则正式 specs 同时存在「关闭」与「启用」两份矛盾约束 |
| A8 | `pubspec.lock` | **禁止改动** | 项目铁律；`git diff pubspec.lock` MUST 为空 |
| A9 | `pdfrx_engine-0.4.5` pub-cache 热补丁 | 不纳入改动集合 | 位于用户缓存、不入库；缓存被清需重打；MUST NOT 误判为依赖策略问题（design D5） |

实施 change 另须产出 `delivery.md`，单列 §D 的「受限宿主失败与处置」章节。

---

## B. 回滚方式（tasks 2.3）

按序执行，每步复核后再进入下一步：

1. `git revert <实施 change 的提交>`（或以 `git apply -R --3way` 回退对应补丁），保留后续无关提交。
2. 恢复 `pubspec.yaml` 的 `flutter: config: enable-swift-package-manager: false`。
3. 回退 A2/A3 的 pbxproj/scheme SPM 引用（参考 `4667dce` 的反向补丁，共 41 行新增），**保留** `VeneraPC.app` 产品名，手工解决三方合并冲突。
4. 若 A4 曾改动，恢复 `DebugProfile.entitlements` 的 `app-sandbox=false`；`Release.entitlements` 始终为 `true`。
5. `git checkout -- macos/Podfile.lock`（若被构建篡改），删除残留 `swiftpm/` 目录。
6. 撤回正式 specs 的 MODIFIED delta，恢复「SHALL 关闭 SPM」表述，**避免正式 specs 留下矛盾约束**。
7. `fvm flutter clean` → `fvm flutter pub get --enforce-lockfile` → 重跑 CocoaPods 解析；必要时重打 `pdfrx_engine-0.4.5` 热补丁。
8. 复验最低门禁：`fvm flutter build macos --debug`、`fvm flutter run -d macos`、`git diff pubspec.lock` 为空、`flutter analyze --fatal-infos --fatal-warnings` 0 项。
9. 回滚后基线回到路径 A；`decision-record.md` 须补记回滚原因、时间与执行环境，**MUST NOT** 静默改配置。

回滚成本评级：**中**（design.md §5 路径 B）。相较路径 A 无需回滚、路径 C 需同时收敛两套工程状态，B 的主要成本在 Xcode 工程三方合并与正式 spec 的 MODIFIED delta 撤回。

---

## C. 冻结验证清单（tasks 3.1）

**执行环境（MUST 记录）**：每次验证登记「终端类型 + probe 退出码」。主验收环境 = **VSCode 内置终端**（owner 2026-11-29 04:31 实测 `exit=0`）；CI `macos-15` 待实机 probe、不得由配置推断；WorkBuddy 内置终端（`exit=71`）只用于记录 §D 的预期失败，不得作为验收通过环境。

**前置准备**：跑 fvm 前 `export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897`；跑 analyze 前先在 `tool/code_audit` 执行 `fvm dart pub get --enforce-lockfile`（否则出现 38 项未解析依赖假阳性）；GUI 走查用 `DISPLAY=:1` 隔离数据目录，截图只留 `/tmp`、不入库。

| # | 验证项 | 命令 / 检查 | 通过判定 |
|---|---|---|---|
| C1 | 环境登记 | `sandbox-exec -p '(version 1)(allow default)' /usr/bin/true; echo "exit=$?"` | 主验收环境 `exit=0`，且交付说明记录终端类型与退出码 |
| C2 | debug 构建 | `fvm flutter build macos --debug` | 成功，无 `Could not resolve package dependencies: sandbox-exec: sandbox_apply` 失败 |
| C3 | debug 启动 | `fvm flutter run -d macos` | 应用启动、Syncing 完成、Dart VM Service 就绪；无 `SYSCALL_SET_USERLAND_PROFILE` / `_libsecinit_appsandbox` 崩溃 |
| C4 | Release 构建 | `fvm flutter build macos --release` | 成功，产物为 `build/macos/Build/Products/Release/VeneraPC.app` |
| C5 | 发布产物校验 | `python3 .github/scripts/check_release_artifacts.py --app build/macos/Build/Products/Release/VeneraPC.app` | 不含用户数据（沿用 `dev-release-data-isolation` 校验脚本） |
| C6 | 锁文件 | `git diff pubspec.lock`、`git diff --numstat -- pubspec.lock` | 输出均为空（项目铁律） |
| C7 | 静态分析 | `flutter analyze --fatal-infos --fatal-warnings` | **0 项**（保持基线 0，不得新增） |
| C8 | 数据目录隔离 | 启动日志 | `mode=debug` 且 `dataPath` 仍带 `dev`，隔离不回退 |
| C9 | Release entitlements | `git diff macos/Runner/Release.entitlements` | 为空，`app-sandbox=true` 保持 |
| C10 | SPM 集成复核 | Xcode / 文件核对 | `FlutterGeneratedPluginSwiftPackage` 为 target dependency、`Run Prepare Flutter Framework Script` 为 Build pre-action（官方 for-app-developers 检查项） |
| C11 | 插件解析结果 | 构建日志逐项记录 | 10 个仅 podspec 插件（`desktop_webview_window`、`flutter_7zip`、`flutter_inappwebview_macos`、`flutter_memory_info`、`flutter_qjs`、`irondash_engine_context`、`lodepng_flutter`、`rhttp`、`super_native_extensions`、`zip_flutter`）逐个标注「自动转换 / 回退 CocoaPods / 阻断」，不得笼统写「通过」 |
| C12 | SPM 失败残留 | `git status --short`、`ls macos/` | 无 `swiftpm/` 残留；`Podfile.lock` 差异仅限 `FlutterMacOS` SPEC CHECKSUM |
| C13 | 契约一致性 | 核对正式 specs | MODIFIED delta 已合入，不存在「关闭 SPM」与「启用 SPM」并存 |
| C14 | 格式门禁 | `git diff --check` | 通过 |
| C15 | 既有债务 | 验收报告 | S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机证据仍标注「待补」，**不得计为已通过**（design.md Risks、AGENTS.md §4） |

**冻结声明**：本清单为实施 change 的验收下限，实施 change 只能在 owner 同意下**增补**，MUST NOT 删减条目或降低判定标准；验证结果 MUST 区分「非受限终端通过」与「受限终端受限」两类环境（spec Requirement 4）。界面截图依旧不入库（AGENTS.md §3 图片提交规则）。

---

## D. 受限宿主下 debug 启动失败的显式处置（tasks 3.2）

**判定依据**：probe `exit≠0`（如 WorkBuddy 内置终端的 `71`）+ `sandbox-exec: sandbox_apply: Operation not permitted`。

**两类预期失败（2026-11-29 历史观测，见当日工作日志）**

| 阶段 | 现象 | 根因 |
|---|---|---|
| 构建 | `Could not resolve package dependencies: sandbox-exec: sandbox_apply: Operation not permitted` | SwiftPM 解析包清单时二次调用 `sandbox-exec`，与外层 Seatbelt 沙盒嵌套被拒 |
| 运行 | `_libsecinit_appsandbox` / `SYSCALL_SET_USERLAND_PROFILE` 崩溃 → Flutter 报 "log reader stopped unexpectedly" | debug 应用 App Sandbox 在已受限宿主中再次申请沙盒 |

**定性**：属**已知环境限制，非回归缺陷**。验收结论 MUST 区分「非受限终端通过」与「受限终端受限」两类环境，不得混为一谈，也不得以「构建通过」替代对失败原因的说明（design D4、spec Requirement 4）。

**显式处置（文档化选择，不自动执行）**

1. 开发统一在 **VSCode 内置终端**（已实测 `exit=0`）或普通终端执行 `fvm flutter build/run`；
2. CI 使用非沙盒 runner——`macos-15` 须先实机跑 §3 probe 确认，**不得由 workflow 配置推断**；
3. 提供文档化环境检查命令（`sandbox-exec -p '(version 1)(allow default)' /usr/bin/true; echo "exit=$?"`），并在交付说明中写明失败原因与所采用的处置。

**禁止事项**

- MUST NOT 自动或静默切换 `enable-swift-package-manager`（含脚本按环境改配置）；
- MUST NOT 以「构建通过」掩盖失败，或省略终端类型 / probe 退出码记录；
- MUST NOT 将受限失败计为回归缺陷而回退已验收功能；
- MUST NOT 用 `SWIFTPM_DISABLE_SANDBOX=1` 之类的未验证开关绕过（2026-11-29 已实测无效）。

**文档位置**

- 本 change：`decision-record.md` §3 环境矩阵与「环境差异结论」（已记录）；本文件 §D；
- 实施 change：`delivery.md` MUST 单列「受限宿主失败与处置」章节，逐项列出终端类型、probe 退出码、失败阶段、根因与处置；
- 若需同步 `AGENTS.md` §3「环境要点」，须列入**实施 change 的 tasks**，本规划 change 不改动 AGENTS.md。

---

## E. `DebugProfile.entitlements` 独立评估项（tasks 3.2）

**正交性**：App Sandbox 关闭与 SPM 相互独立（design D4）。回归 SPM 只改变依赖解析路径，**不会**自动解决运行阶段的嵌套沙盒崩溃；反之，也不能以「已关闭 App Sandbox」为由跳过 SPM 回归验证。

**当前基线**：debug/profile `com.apple.security.app-sandbox=false`（2026-11-29 前次修复）；Release 保持 `true` 且 MUST 不变。

**实施 change MUST 单列执行**：在**非受限终端**（VSCode 内置终端，probe=0）下，把 debug 的 `app-sandbox` 恢复为 `true` 后重跑 `fvm flutter run -d macos`，检查是否仍触发 `SYSCALL_SET_USERLAND_PROFILE` 崩溃与崩溃报告（`.ips`）：

- 若不再崩溃 → **单独提交**恢复 `true` 的改动，附启动日志与崩溃报告检查证据；
- 若仍崩溃 → 保持 `false`，在交付说明中记录原因、复现条件与环境，不假定可一并解决。

**约束**：该评估项 MUST NOT 与 A1–A3（开关与 Xcode 工程改动）捆绑提交；MUST NOT 被 §C 的 C2–C4 构建/启动通过项替代；`Release.entitlements` 不参与本评估，始终 `true`。

---

## F. 契约检查与债务边界

- spec Requirement 2：实施 change 的 delta 与 tasks MUST 包含对 `distribution/macos-debug-build-environment` 的 MODIFIED delta、§C 全部验证项与 §B 回滚方式。
- spec Requirement 3：本 change 及实施 change 生效前，`enable-swift-package-manager: false`、`pubspec.lock` 零差异、Podfile.lock 仅 checksum 刷新、Release App Sandbox `true` 仍为生效约束。
- spec Requirement 4：受限宿主失败须显式记录处置，验收结论区分两类环境。
- S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机证据仍为既有债务（AGENTS.md §4、BACKLOG ACC），本契约不将其纳入已通过项。
- `pdfrx_engine-0.4.5` pub-cache 热补丁不入库，回归 SPM 时不得误判为依赖策略问题。

---

## G. 使用约束

- 本契约**不授权**任何工程改动；3.3 另立实施 change、条件 4 判定与实施排期、提交、归档均待 owner 单独授权。
- 本契约不执行 `openspec archive`，不改动正式 specs，不恢复 SPM 集成。
- 若 owner 改选路径 C、修订 D3 触发条件，或 Flutter 官方给出移除 SPM 关闭开关的具体版本，本契约须重新评审并更新 §A / §C。
