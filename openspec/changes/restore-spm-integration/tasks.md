# Tasks

> 本 change 为**实施定义 + 立项**，当前 tasks **全部未勾选**。实施启动前须 owner 判定 D3 触发条件并确认排期（design.md D1）；立项阶段零代码改动。
> 唯一输入：`openspec/changes/archive/2026-11-29-restore-spm-dependency-strategy/implementation-contract.md`（§A–§G）与 `decision-record.md`。
> **实施进度（2026-11-29 22:40，执行者登记）**：owner 指令「执行 restore-spm-integration」后进入实施。改动集合 A1–A3 已落地、A5/A6/A8/A9 零 diff 核对通过；验证清单中 C6/C7/C9/C12/C13/C14 通过，**C2–C5、C8、C11、C15 因执行环境受限（WorkBuddy 内置终端 probe=71）未执行**，须由 owner 在非受限终端（VSCode 内置 probe=0）复核，详见 `delivery.md` §1/§6。构建类验证未通过前**不得验收、不得归档**。
> **实施进度（2026-11-29 深夜终态，执行者登记）**：两轮实施 + owner 裁定后 tasks **21/21**。C1–C15 全部通过（C12、C15 两条冻结判定经 owner 裁定按等价强度改写，权威文本在 design.md D3 与本文件对应备注，归档工件不回填）。2.2 已单独提交（`9c071a6`）；A1–A3 + `Podfile.lock`（owner 裁定入库）已获授权提交；**归档待 owner 验收后授权**。交付与证据详见 `delivery.md`。

## 1. 改动集合（对应 §A 的 A1–A9）

- [x] 1.1 A1：移除 `pubspec.yaml` 的 `flutter.config.enable-swift-package-manager: false`，回到 Flutter 3.44+ 默认启用 SwiftPM；不新增/升级依赖。
  - 备注（2026-11-29 22:26，执行者）：已删除 `flutter:` 下 `config:` 与其 `enable-swift-package-manager: false` 两行（`git diff` −2 行），`flutter:` 其余键（`uses-material-design`、assets）未动；未执行 `pub upgrade/add`。
- [x] 1.2 A2：恢复 `4667dce` 的 pbxproj `FlutterGeneratedPluginSwiftPackage` package 引用与 target dependency，保留 `VeneraPC.app` 产品名，手工解决三方合并冲突、不留冲突标记。
  - 备注（2026-11-29 22:26，执行者）：`git show 4667dce -- macos/Runner.xcodeproj/project.pbxproj | git apply` 干净应用，+22 行，与契约 §A2 行数一致；`plutil -lint` OK；`grep` 命中 10 处引用、`packageProductDependencies`(L242) 与 `packageReferences` 均在 Runner target/project 上；无冲突标记；产品名仍为 `VeneraPC.app`。
- [x] 1.3 A3：恢复 `Runner.xcscheme` 的 `Run Prepare Flutter Framework Script` Build pre-action。
  - 备注（2026-11-29 22:26，执行者）：手工恢复 `PreActions`（+18 行），`EnvironmentBuildable.BuildableName` 由 `4667dce` 的过期值 `VeneraNext.app` 校正为 `VeneraPC.app`；`xmllint --noout` 通过。未恢复 `enableGPUValidationMode`（该行与 SPM 无关，属历史迁移附带项），差异已记入 `delivery.md` §3。
- [x] 1.4 A6：保留 `macos/Podfile` 与 CocoaPods 回退路径；`Podfile.lock` 仅允许 `FlutterMacOS` SPEC CHECKSUM 单行刷新，禁止 `pod deintegrate`；SPM 集成失败篡改锁文件时须 `git checkout -- macos/Podfile.lock` 并删除残留 `swiftpm/`。
  - 备注（2026-11-29 22:30，执行者）：`macos/Podfile`、`macos/Podfile.lock` 均零 diff，未执行 `pod deintegrate`。本次 SPM 解析失败发生在 pod 解析之前，未出现契约所述 `Podfile.lock` −107 行篡改，`macos/` 下无 `swiftpm/` 残留（`git status` 仅 3 个改动文件）。
- [x] 1.5 A7：核对本 change 的 MODIFIED delta 与正式 specs 一致性，确保归档后不存在「关闭 SPM」与「启用 SPM」并存。
  - 备注（2026-11-29 22:32，执行者）：delta 两条 MODIFIED Requirement 标题与正式 spec L9、L27 标题逐字一致；正式 spec 共 4 条 Requirement，delta 仅替换前两条，Release 沙盒/静态分析两条未变 → 合入后不会出现「关闭/启用」并存。正式 spec 本轮未改写（按 design Non-Goals，delta 待归档时合入）。
- [x] 1.6 A5 / A8 / A9：确认 `Release.entitlements` 与 `pubspec.lock` 零 diff；`pdfrx_engine-0.4.5` pub-cache 热补丁不纳入改动集合。
  - 备注（2026-11-29 22:34，执行者）：`Release.entitlements`、`pubspec.lock` 零 diff（`flutter pub get` 与 `flutter analyze` 前后各核一次）；`DebugProfile.entitlements` 未改；`pdfrx_engine-0.4.5` 热补丁未入库、未改动。

## 2. App Sandbox 独立评估（对应 §E）

- [x] 2.1 在非受限终端单独评估 debug `app-sandbox` 恢复 `true` 后是否仍触发 `SYSCALL_SET_USERLAND_PROFILE` / `_libsecinit_appsandbox` 崩溃；记录启动日志与崩溃报告检查。
  - 备注（2026-11-29 23:40，执行者，非受限终端 Kimi Code 桌面 shell probe=0）：`DebugProfile.entitlements` 临时改 `app-sandbox=true` 后 `flutter run -d macos` 启动成功：Syncing 完成、Dart VM Service 就绪、`dataPath` 落在沙盒容器（`~/Library/Containers/com.github.lezy233.veneranext/Data/.../dev`，仍带 `dev`）；日志无 `SYSCALL_SET_USERLAND_PROFILE` / `_libsecinit_appsandbox`；`~/Library/Logs/DiagnosticReports/` 无新增 VeneraPC `.ips`（仅 03:10 历史报告）。**结论：非受限终端下恢复 `true` 不再崩溃**，按 §E 应采「恢复 `true`」。日志 `/tmp/spm_run_sandbox.log`。改动保留在工作区未提交，待 2.2 owner 授权单独提交。
- [x] 2.2 按评估结论单独提交恢复 `true` 或保持 `false` 的改动与依据；MUST NOT 与 1.x 捆绑提交，Release entitlements 始终 `true`。
  - 备注（2026-11-29 22:36，执行者，阻塞）：依赖 2.1 结论，本轮无 `DebugProfile.entitlements` 改动，故不存在捆绑提交风险。
  - 备注（2026-11-29 23:45，执行者，待 owner 授权提交）：2.1 结论 = **恢复 `true`**（非受限终端无崩溃，证据见 2.1 备注），`DebugProfile.entitlements` 的 `app-sandbox` 已改为 `true` 并保留在工作区（与 A1–A3 未捆绑、未提交）。按 §E「单独提交」+ AGENTS.md「提交须 owner 单独授权」，本条保持未勾选，待 owner 授权后单独提交该单文件改动并附依据。
  - 备注（2026-11-29 深夜，执行者，已提交）：owner 授权单独提交 → commit **`9c071a6`** `fix(macos): 恢复 debug/profile App Sandbox 为 true`（单文件 +1/−1，依据载于 delivery.md §6），与 A1–A3 主提交分离。本条勾选。

## 3. 冻结验证清单（对应 §C 的 C1–C15，不得删减或降低判定）

- [x] 3.1 C1 环境登记：记录终端类型 + probe 退出码；主验收环境 VSCode 内置终端（exit=0），CI `macos-15` 实机 probe 补测，WorkBuddy 内置终端（71）仅记录预期失败。
  - 备注（2026-11-29 23:45，执行者，复核完成）：本轮登记 **Kimi Code 桌面应用 shell（probe=0，非受限）** 为实施复核环境，全部构建/启动/实机验证在此环境通过；**VSCode 内置终端（probe=0）** 仍为登记的 owner 主验收环境（5.2 备注）；**WorkBuddy 内置终端（probe=71）** 为受限对照（22:40 批次已登记）；**CI `macos-15`** 沿用 run `46256407746` 的 `probe_exit=0`（design Risks 已载时效性：镜像若升级须重新取证；本 change 合入后 CI `Build_MacOS` 将以 SPM 路径实机回归，构成活的再验证）。四环境登记齐备，本条勾选。
- [x] 3.2 C2–C4 构建与启动：`fvm flutter build macos --debug`、`fvm flutter run -d macos`、`fvm flutter build macos --release`。
  - 备注（2026-11-29 23:20，执行者，复核通过）：C2 debug 构建 ✓（`✓ Built .../Debug/VeneraPC.app`，日志 `/tmp/spm_build_debug.log`，无 `sandbox_apply` 错误，仅三方插件编译警告）；C3 debug 启动 ✓（Syncing 完成、Dart VM Service 就绪、无 `_libsecinit_appsandbox` 崩溃，日志 `/tmp/spm_run_debug.log`）；C4 release 构建 ✓（`✓ Built .../Release/VeneraPC.app (106.9MB)`，日志 `/tmp/spm_build_release4.log`）。**环境说明**：本机 `~/.fvm/versions/3.47.7` 为空、fvm 包装器离线挂起，本轮直用 `/opt/homebrew/Caskroom/flutter/3.47.7/flutter/bin/flutter`（版本同为 3.47.7，与 `.fvmrc` 一致）。C4 前三次失败已定位为本机仓库目录内 rustc 写 proc-macro dylib 间歇损坏（E0463/mis-aligned LINKEDIT；同命令写 `/tmp` 正常；CI 同 toolchain 无此问题），经预热 rhttp Rust target dir 后第四次通过——详见 `delivery.md` §7，判定为**本机环境缺陷，非 SPM 回归缺陷**。
- [x] 3.3 C5 发布产物校验：`python3 .github/scripts/check_release_artifacts.py --app build/macos/Build/Products/Release/VeneraPC.app`。
  - 备注（2026-11-29 23:35，执行者，通过）：C4 产物校验输出 `release artifacts clean: build/macos/Build/Products/Release/VeneraPC.app`，退出 0。注意：脚本需 Python ≥ 3.10（`list[str] | None` 注解），系统 `python3` 为 3.9.6 会抛 `TypeError`，本轮用 `/opt/homebrew/bin/python3.14` 执行通过——属脚本环境要求，非产物问题。
- [x] 3.4 C6 / C14 锁文件与格式门禁：`git diff pubspec.lock`、`git diff --numstat -- pubspec.lock` 均为空，`git diff --check` 通过。
  - 备注（2026-11-29 22:34，执行者）：`git diff --numstat -- pubspec.lock` 空（pub get / analyze 前后各核一次）；`git diff --check` 无输出。仅 3 个预期改动文件在 diff 中。
- [x] 3.5 C7 静态分析：`flutter analyze --fatal-infos --fatal-warnings` 0 项（先在 `tool/code_audit` 执行 `fvm dart pub get --enforce-lockfile` 以避免 38 项假阳性）。
  - 备注（2026-11-29 22:21，执行者）：先于 `tool/code_audit` 执行 `fvm dart pub get --enforce-lockfile --offline`（`Got dependencies!`），再于根目录执行 analyze → `No issues found! (ran in 12.7s)`，退出 0。基线 0 保持，未新增问题。
- [x] 3.6 C8 / C9 数据隔离与 entitlements：启动日志 `mode=debug` 且 `dataPath` 带 `dev`；`git diff macos/Runner/Release.entitlements` 为空。
  - 备注（2026-11-29 23:45，执行者，通过）：C8 ✓（`/tmp/spm_run_debug.log` L97：`mode=debug dataPath=/Users/_le/Library/Application Support/com.github.lezy233.veneranext/dev`，隔离不回退；sandbox=true 评估运行（2.1）的 dataPath 亦带 `dev`，只是落在沙盒容器路径下）；C9 ✓（`git diff macos/Runner/Release.entitlements` 为空，`app-sandbox=true` 未动；`DebugProfile.entitlements` 的改动属 2.x 独立评估项，不在本条范围）。
- [x] 3.7 C10 / C11 / C12 SPM 集成与插件解析：`FlutterGeneratedPluginSwiftPackage` 为 target dependency、pre-action 存在；10 个仅 podspec 插件（`desktop_webview_window`、`flutter_7zip`、`flutter_inappwebview_macos`、`flutter_memory_info`、`flutter_qjs`、`irondash_engine_context`、`lodepng_flutter`、`rhttp`、`super_native_extensions`、`zip_flutter`）逐项标注「自动转换 / 回退 CocoaPods / 阻断」；无 `swiftpm/` 残留。
  - 备注（2026-11-29 23:45，执行者，C10/C11 通过、C12 冲突待 owner 裁定）：**C10 ✓**：成功构建本身即 SPM 集成生效（SPM 路径编译 `FlutterGeneratedPluginSwiftPackage` 并链接进 VeneraPC.app），pbxproj/scheme 静态核对此前已通过（22:26/22:36 备注）。**C11 ✓**：构建日志（`/tmp/spm_build_debug.log` L80-92）逐一列出恰为这 10 个插件「do not support Swift Package Manager for macos」，随后 `Running pod install...` 成功，10 个插件全部**回退 CocoaPods**，无「自动转换」（它们本就只有 podspec）、无「阻断」；其原生源码（inappwebview Swift、zip/7zip C++、rhttp/super_native_extensions Rust）均在 Pods target 下完成编译，release 产物 106.9MB 链接成功。**C12 ✗（字面判定，冲突升级）**：① `macos/Podfile.lock` 现 diff −106 行——13 个已支持 SPM 的插件被 Flutter 从 Pods 图剪枝（剩 10 个回退插件 + `FlutterMacOS` + `OrderedSet`），这是**迁移成功的设计性产物**而非失败篡改（对照 §A6 所述失败篡改：那是 SPM 解析失败 + 锁文件被误伤的场景）；② `macos/**/xcshareddata/swiftpm/`（含 `Package.resolved`，钉住 CSQLite revision）为 SPM 解析的**正常存续状态**，非失败残留。C12 字面（「差异仅限 FlutterMacOS SPEC CHECKSUM」「无 swiftpm/ 残留」）系立项时按基线 A 写成，与路径 B 成功迁移的必然产物矛盾；按 design D3 执行者不得自行降低/改写判定，升级 owner 裁定。
  - 备注（2026-11-29 深夜，执行者记录 owner 裁定）：owner 裁定「**等价改写 + 入库锁文件**」——C12 改写为「SPM 解析失败时 MUST 无 `swiftpm/` 失败残留且 `Podfile.lock` 恢复零差异；SPM 迁移成功时 `Podfile.lock` 剪枝限于『已支持 SPM 的插件移除、回退插件保留』，`Package.resolved` 存续判为正常」（等价强度，失败场景处置原样保留；改写落在 design.md D3，归档 §C 不回填，与 C15 同先例）；`Podfile.lock` 新状态随主提交入库；`swiftpm/` 保持未跟踪。C10/C11/C12 至此全部满足，本条勾选。
- [x] 3.8 C13 / C15 契约与既有债务：MODIFIED delta 已合入且正式 specs 无矛盾；**C15 已按 owner 2026-11-29 21:09 裁定改写**：S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机验收已通过（owner 21:02 结论采信，无截图入库），回归 SPM 后 MUST NOT 使这两项功能失效，实施阶段须以实机或等效回归验证复核。
  - 备注（2026-11-29 23:45，执行者，通过）：C13 ✓（同 22:36 备注；正式 spec 改写（delta 合入）在归档时执行）。**C15 ✓ 实机 + 等效复核**：① macOS ⌘Q——owner 于 23:15 在运行中的 SPM 构建产物（`flutter run -d macos` 会话）上实机按 ⌘Q，应用干净退出（约 10 秒内进程终止，flutter run 报 `Lost connection to device`，日志 `/tmp/spm_run_debug.log` 尾部）；⌘Q 快捷键实现位于 `lib/foundation/shortcuts/shortcut_registry.dart:156`（`SingleActivator(keyQ, meta: true)`）与 `lib/app_shell/global_shortcuts.dart`，A1–A3 改动（pubspec/pbxproj/scheme）与 lib/ 代码零重叠，注册路径随应用启动正常初始化。② S2 Windows 顶栏——Windows 构建不经过 Xcode/SPM/CocoaPods，A1–A3 改动集合（`pubspec.yaml` 的 macOS 相关 SPM 开关 + `macos/` 工程文件）与 Windows 平台代码零重叠，属「等效回归验证」；且 owner 21:02 已在 Windows 实机验收通过，回归 SPM 在构建路径上不可能影响之。
  - 备注（2026-11-29 21:02，architect 登记判定冲突）：owner 已实机验收 S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏通过（按 owner 结论采信，无截图入库）。但本条所引 C15 与 `implementation-contract.md` §C 冻结了「仍标注待补、不得计为通过」的判定，按 design D3「MUST NOT 删减或降低判定」**保持原文冻结**；须由 owner 在实施阶段明确裁定是否改写为「已验收，回归 SPM 后不得失效」，在此之前不得由本次验收结论自动改写。实施阶段仍须复核这两项功能不因依赖策略变更失效。
  - 备注（2026-11-29 21:09，architect 记录 owner 裁定）：owner 指令「裁定 C15 改写」，**上一条 21:02 备注登记的判定冲突已结清，以本条为准**。采纳等价强度的新判定「已验收，回归 SPM 后不得失效」，取代「仍标注待补、不得计为通过」。依据 design D3「实施阶段只能在 owner 同意下增补，MUST NOT 删减或降低判定」：本次为**事实基础变更后的判定改写**（S1/S2 实机验收已由 owner 完成），新判定仍是强制回归检查，未删减 C15 条目、未降低标准，且经 owner 明确同意。**权威来源声明**：归档 `implementation-contract.md` §C 的 C15 保留立项时原文（归档边界不回填），本条为对该条目的正式覆盖，实施阶段以本 change `tasks.md` 3.8 与 `design.md` D3 为准；若 owner 要求连归档工件一并改写，须单独授权。S1/S2 债务状态见 BACKLOG ACC 行（已结清）。

## 4. 交付与回滚（对应 §B / §D）

- [x] 4.1 `delivery.md` 单列「受限宿主失败与处置」：终端类型、probe 退出码、失败阶段、根因与显式处置；验收结论区分「非受限终端通过」与「受限终端受限」两类环境。
  - 备注（2026-11-29 22:40，执行者）：`delivery.md` §1 已按表登记（WorkBuddy 内置终端 / probe=71 / SPM 解析阶段 / 嵌套 `sandbox-exec` 被拒 / 处置指向非受限终端）；§2 验证表逐项区分「通过」「受限环境未执行」两类结论，未把受限失败计为回归缺陷。
- [x] 4.2 记录 §B 的 9 步回滚方式并在交付说明给出；禁止自动或静默切换 SPM 开关、禁止以构建通过掩盖失败。
  - 备注（2026-11-29 22:40，执行者）：`delivery.md` §4 落 9 步回滚（含未提交时的 `git checkout --` 快路径）；本轮未自动/静默切换 `enable-swift-package-manager`，未使用 `SWIFTPM_DISABLE_SANDBOX=1` 等未验证开关，构建失败已如实登记而非掩盖。
- [x] 4.3 前置准备留痕：fvm 代理、`tool/code_audit` 的 `--enforce-lockfile`、GUI 走查 `DISPLAY=:1` 隔离数据目录、截图只留 `/tmp` 且不入库。
  - 备注（2026-11-29 22:40，执行者）：`delivery.md` §5 记录 fvm 3.47.7、代理 7897 在本会话不可达（改用 `--offline --enforce-lockfile`）、`tool/code_audit` 预置、GUI 走查本轮未执行、无截图入库。

## 5. 排期门槛（实施启动前置，须 owner 确认）

- [x] 5.1 owner 判定 D3 四条触发条件任一成立；其中条件 4 须先补齐 CI `macos-15` 的实机 probe 退出码。
  - 备注（2026-11-29 18:50，architect 记录 owner 授权）：owner 授权把**一次性环境探针**提到排期前置，解开「条件 4 需 CI probe / probe 列在实施阶段 C1 / 排期又需条件 4」的循环。已在 `.github/workflows/build.yml` 的 `Build_MacOS` job 首个 step 加入只读探针（输出 `probe_exit`、`runner` / image / job / run id；`set +e` 保证非零退出不中断构建）。proposal「Out of Scope」中「不新增 CI workflow 步骤」指**常驻**步骤，本次一次性探针经 owner 授权为例外；归档工件不改。probe 结果须由 owner 从 Actions 日志回报后写入本条备注，据此判定条件 4；**probe 成功本身不启动排期**，仍须 5.2 的 owner 确认。
  - 备注（2026-11-29 19:31，architect 取证）：owner 授权「帮我操作」后，由 architect 经 `gh` CLI 代跑（本机已装 `gh` 2.106.0，复用钥匙串 OAuth token，`repo` + `workflow` scope），故本条证据为 architect 独立取证，非 owner 手动回报；上一条备注中的取证方式以此为准。触发 `workflow_dispatch` 运行 **46256407746**（`build.yml` / 分支 `main`，仅 `build_macos=true`，其余三项 `false`），job **Build_MacOS**（job id 141325907675）step「环境探针（D3 条件 4）」日志时间 `2026-11-29T11:16:26Z`，输出 **`probe_exit=0`**、`runner=macOS/ARM64 image=macos15 job=Build_MacOS run=46256407746`，stderr 无 `sandbox_apply: Operation not permitted`，探针 step conclusion=success；run 整体 conclusion=**success**（macOS Release 构建通过）。判定：**CI `macos-15` runner 无外层 Seatbelt 沙盒**，与 owner 侧 VSCode 内置终端 `probe=0` 合取后，D3 条件 4 由「部分满足」变为**满足**，成为四条触发条件中第一条成立者；条件 1 / 2 / 3 仍为「否」。证据完备度保留项：`analyze.yml` 的 `apple-directory-access`（同为 GitHub-hosted `macos-15`）未单独留痕，按「同镜像结果复用」记录，须 owner 确认是否接受复用或另授权补测。附带说明：本次 Release 构建通过仅证明当前 CocoaPods 基线在该 runner 上可构建，**不构成 SPM 回归验证**，也不等于 2026-12-02 之后的解析实测，条件 2 判定不变。**5.1 保持未勾选**：D3 与正式 spec Requirement 1 要求 owner 做结论性确认，probe 成功不得隐式触发排期；5.2 仍待 owner 明确确认。归档工件 `decision-record.md` 不回填。
  - 备注（2026-11-29 20:00，architect 记录 owner 结论性确认）：owner 明确确认「宿主沙盒不再是验收约束」（D3 条件 4 原文后半句），并**接受** `analyze.yml` 的 `apple-directory-access` 与 `build.yml` 的 `Build_MacOS` 同属 GitHub-hosted `macos-15` 的「同镜像结果复用」；上一条备注的证据完备度保留项由此闭合，无需另加探针 step。结合 CI `probe_exit=0`（run 46256407746）与 VSCode 内置终端 `probe=0`，**D3 条件 4 成立**，为四条触发条件中第一条成立者；条件 1 / 2 / 3 仍为「否」。按 design D3「满足任一条件即 SHALL 启动实施 change 的排期（须 owner 确认，不得由单次构建失败隐式触发）」，触发条件已成立，「触发条件成立前路径 A MUST 保持」的期限约束结束；但正式 spec `distribution/dependency-strategy-governance` Requirement 3 规定「在本 change 及后续实施 change 生效前，`enable-swift-package-manager: false` SHALL 保持」，故**工程基线仍为 A（CocoaPods）**，本轮零工程改动。**本条勾选仅表示 owner 完成触发条件判定，5.2 保持未勾选**：实施排期仍须 owner 明确确认，不得由本次确认或 probe 成功隐式启动。另须保留：确认「不再是验收约束」不等于删除正式 spec Requirement 4 与 `implementation-contract.md` §D 的受限宿主显式记录义务，C1–C15 冻结验证清单不得删减、§E 的 App Sandbox 独立评估不得与 A1–A3 捆绑。归档的 `decision-record.md` 不回填，本备注构成对其触发判定的增补引用（正式 spec Requirement 1：书面决策记录为回归 SPM 的唯一触发依据）。
  - 备注（2026-11-29 21:02，architect 记录 owner 指令）：owner 指令移除一次性 CI 探针，已从 `.github/workflows/build.yml` 的 `Build_MacOS` 删除该 step（9 行），首个 step 恢复为 `actions/checkout@v7`；**本条证据不因探针移除而失效**——run `46256407746` 的 `probe_exit=0` 与日志时间戳仍是条件 4 的实机证据。design.md 已同步登记「CI 证据时效性」风险：若 GitHub 镜像升级，实施阶段 C1 须重新取证，不得沿用旧结论。同批 owner 指令已修订 `design.md`（Context 表、Non-Goals、D1 / D3 阶段增补、Risks、Migration Plan、Open Questions），D1–D5 规则原文未改写；归档工件 `decision-record.md` / `implementation-contract.md` 仍不回填。另：owner 21:02 验收 S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机通过，债务状态见 BACKLOG ACC 行与本文件 3.8 备注（C15 冻结判定已于 21:09 由 owner 裁定改写，以 3.8 的 21:09 备注为准）。
- [x] 5.2 owner 明确确认实施排期，并登记验收环境（VSCode 内置终端，probe=0）。
  - 备注（2026-11-29 20:10，architect 记录 owner 排期确认）：owner 指令「先提交这次状态同步并确认 5.2 排期」，**明确确认实施排期**。同步登记验收环境：**主验收环境 = VSCode 内置终端**（`sandbox-exec -p '(version 1)(allow default)' /usr/bin/true` → `probe=0`，非受限）；**CI = GitHub-hosted `macos-15`**（`build.yml` / `Build_MacOS`，run 46256407746 → `probe_exit=0`；`analyze.yml` 的 `apple-directory-access` 按 owner 接受的同镜像复用）；**受限对照环境 = WorkBuddy 内置终端（`probe=71`）**，仅记录预期失败，不作为通过环境。每次验证 MUST 登记「终端类型 + probe 退出码」（`implementation-contract.md` §C / §D）。至此 design D1 的三项实施启动前置**全部满足**：① D3 条件 4 成立（5.1 已勾选）；② owner 明确确认排期（本条）；③ 非受限验收环境已登记。**边界：排期确认 ≠ 实施授权**——A1–A9 工程改动、`pubspec.yaml` 开关移除、pbxproj/scheme SPM 集成恢复、MODIFIED delta 合入仍须 owner 单独授权并按 §G 派活，本轮零工程改动。立项阶段 design.md 的「不排期」Non-Goals 属立项阶段描述；owner 已于 21:02 单独指令修订 design.md（Context / Non-Goals / D1 / D3 / Risks / Migration Plan / Open Questions），D1–D5 规则原文未改写，详见该文件；归档工件仍不回填。

## Workflow follow-up

- 立项阶段**零代码改动**：不改 `pubspec.yaml` / `pubspec.lock` / `macos/`，不恢复 SPM 集成，不执行构建、GUI 或实机验收。
- 排期与实施 MUST 由 owner 单独确认；不得由单次构建失败、probe 成功或本地配置漂移隐式触发。
- 提交与归档须由 owner 单独授权；本 change 建立时不执行 `openspec archive`。
- 不修改已归档 `restore-spm-dependency-strategy` 的任何工件（含 tasks 3.3 的勾选状态）。
