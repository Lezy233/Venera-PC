# Tasks

## 1. 根因核对与误判排除

- [x] 1.1 复现 `fvm flutter run -d macos` 报错并锁定阶段。备注：失败于 "Adding Swift Package Manager integration"，报 `xcodebuild: error: Could not resolve package dependencies: sandbox-exec: sandbox_apply: Operation not permitted`；FVM 4.3.2 / Flutter 3.47.7（与 `.fvmrc` 一致）/ Xcode 27.2 / macOS 27.2.1 版本匹配，排除版本问题。
- [x] 1.2 验证嵌套沙盒假设。备注：`sandbox-exec -p '(version 1)(allow default)' /usr/bin/true` 在默认与禁用工具沙盒两种模式下均返回 71；`SWIFTPM_DISABLE_SANDBOX=1` 无效；全局 `flutter config --no-enable-swift-package-manager` 单独使用亦无效（pbxproj 仍有 SPM 引用）。环境变量 `SANDBOX_CENTER_IPC_ADDRESS` 与 PATH 中 shim 佐证宿主沙盒。
- [x] 1.3 核查 owner 怀疑的「debug 模式环境隔离」。备注：`0214a77`（dev-release-data-isolation）改动 22 个文件，**`macos/` 零改动**，仅 `lib/foundation/app.dart` 的 `dev/` 子目录解析 + CI 脚本 + 文档；`DebugProfile.entitlements` 的 App Sandbox 自 `b3a4c61` 初始化即存在；真正引入 Xcode SPM 集成的是 `4667dce`。结论：owner 的怀疑指向错误，但 App Sandbox 确为运行阶段的第二处阻塞。

## 2. 构建链路：移除 SPM 集成

- [x] 2.1 在 `pubspec.yaml` 的 `flutter:` 段加入项目级 `config: enable-swift-package-manager: false`。备注：采用 Flutter 官方 per-project 写法，写入仓库后对所有贡献者与 CI 生效，不污染用户全局 `flutter config`；全局配置在实验后已恢复默认 `true`。
- [x] 2.2 精确回退 `4667dce` 对 pbxproj 与 scheme 的 SPM 集成，保留 `3ba1b0a` rebrand 改动。备注：`git apply -R --3way` 对 pbxproj 干净应用（移除 22 行 SPM 引用）；scheme 出现一处三方合并冲突，手工删除冲突块并保留 `BuildableName = "VeneraPC.app"`；复核 pbxproj 中 SPM 引用为 0、scheme `<PreActions>` 为 0、冲突标记 0、`VeneraPC.app` 保留 6 处。
- [x] 2.3 重打 pub-cache 热补丁。备注：`flutter clean` 后 `pdfrx_engine-0.4.5` 报 380/382 行 nullable 错误；按 AGENTS.md 将 368/380/382/392 行 `cache.` → `cache!.`，备份于 `/tmp/pdf_file_cache.dart.bak`。该补丁位于用户 pub-cache，不入库。
- [x] 2.4 验证构建。备注：`fvm flutter clean && fvm flutter build macos --debug` → `✓ Built build/macos/Build/Products/Debug/VeneraPC.app`；SPM 沙盒错误消失。

## 3. 运行链路：关闭 debug App Sandbox

- [x] 3.1 读取启动崩溃报告并定位第二处阻塞。备注：`~/Library/Logs/DiagnosticReports/VeneraPC-2026-11-29-031043.ips` 显示 `EXC_BREAKPOINT`、`asiSignatures: ["SYSCALL_SET_USERLAND_PROFILE"]`、栈 `_libsecinit_appsandbox`、进程组 `com.tencent.workbuddy.mac`；对应 `flutter run` 报 `Error waiting for a debug connection: The log reader stopped unexpectedly`。
- [x] 3.2 `DebugProfile.entitlements` 将 `com.apple.security.app-sandbox` 置为 `false`，`Release.entitlements` 不动。备注：仅 debug/profile 关闭；Release 保留沙盒与升级兼容。
- [x] 3.3 验证 `fvm flutter run -d macos` 端到端。备注：构建成功、应用启动、`Syncing files to device macOS`、`Flutter run key commands`、Dart VM Service `http://127.0.0.1:61316/...` 就绪；启动日志 `mode=debug dataPath=/Users/_le/Library/Application Support/com.github.lezy233.veneranext/dev` 证明数据隔离仍生效；`Failed to foreground app; open returned 1` 为宿主 GUI 置前限制，不影响调试连接。

## 4. 自检与工件

- [x] 4.1 核对 `pubspec.lock` 零差异。备注：`git diff --stat pubspec.lock` 为空；`macos/Podfile.lock` 仅 `FlutterMacOS` SPEC CHECKSUM 单行刷新（`d0db08dd…` → `c2329901…`），随 change 提交以避免后续构建工作区变脏。
- [x] 4.2 复跑静态分析。备注：直接跑出现 38 项 `tool/code_audit` 未解析依赖假阳性；按 AGENTS.md 在 `tool/code_audit` 执行 `fvm dart pub get --enforce-lockfile` 后，根目录 `fvm flutter analyze --fatal-infos --fatal-warnings` → `No issues found!`（0 项），基线保持。
- [x] 4.3 编写 OpenSpec 工件。备注：`spec-driven` schema，`.openspec.yaml` / `proposal.md` / `design.md` / `specs/distribution/macos-debug-build-environment/spec.md` / `tasks.md` / `delivery.md` 齐全，全部 zh-CN，保留结构标题与 SHALL/MUST 关键词；tasks 每完成一项即勾选。
- [x] 4.4 记录环境侧补丁与后续债务。备注：pub-cache 热补丁不入库；CocoaPods registry 2026-12-02 只读、Flutter 未来不允许关闭 SPM 已在 design.md 与 proposal 的 Out of Scope 登记，建议规划者写入 BACKLOG。

## Workflow follow-up

- owner 在普通终端复核 `fvm flutter run -d macos`，并确认 Release 构建与发布产物校验未受影响；验收通过后再归档本 change 并将 `distribution/macos-debug-build-environment` 合入正式 specs。
- 规划者同步 AGENTS.md §4 当前状态计数；本 change 未归档，不运行 `openspec archive`。
