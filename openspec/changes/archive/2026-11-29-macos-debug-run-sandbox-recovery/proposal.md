# Proposal

## Why

干净 clone 后执行 `fvm flutter run -d macos` 在 "Adding Swift Package Manager integration" 阶段失败：

```
xcodebuild: error: Could not resolve package dependencies:
  sandbox-exec: sandbox_apply: Operation not permitted
```

根因是宿主执行环境已施加一层 macOS Seatbelt 沙盒，而 SwiftPM 在解析包清单时会再次调用 `sandbox-exec`；macOS 沙盒不可嵌套，因此失败。该结论由 `sandbox-exec -p '(version 1)(allow default)' /usr/bin/true` 在普通与禁用工具沙盒两种模式下均返回退出码 71 证实。

需要排除的误判（均已核查）：

- `dev-release-data-isolation`（`0214a77`）只修改 `lib/foundation/app.dart`、CI 脚本与文档，**没有任何 `macos/` 文件改动**；本次成功启动的日志显示 `mode=debug dataPath=.../com.github.lezy233.veneranext/dev`，该能力本身工作正常。
- `DebugProfile.entitlements` 中的 App Sandbox 自项目初始化（`b3a4c61`）即存在，不是近期改动；它影响的是运行阶段而非构建阶段。
- 真正把 SPM 集成写入 Xcode 工程的是 `4667dce chore(macos): 提交 Flutter 的 SPM 迁移配置`（2026-10-18），即 Flutter 3.44+ 自动迁移结果被提交入库。

构建阶段修复后，`flutter run` 又在启动阶段崩溃。崩溃报告 `VeneraPC-2026-11-29-031043.ips` 显示 `asiSignatures: ["SYSCALL_SET_USERLAND_PROFILE"]`、栈为 `_libsecinit_appsandbox`、进程组为 `com.tencent.workbuddy.mac`，表明 debug 应用在嵌套沙盒下初始化自身 App Sandbox 失败。两者是同一宿主限制在构建与运行两个阶段的两种表现。

## What Changes

- 在 `pubspec.yaml` 使用 Flutter 官方的**项目级**配置关闭 SwiftPM，并移除 `4667dce` 引入的 Xcode SPM 集成（pbxproj 的 package 引用、Frameworks/Group 条目与 scheme 的 `Run Prepare Flutter Framework Script` pre-action），使 macOS 构建回到 CocoaPods 路径，不再触发 `xcodebuild -resolvePackageDependencies`。
- `macos/Runner/DebugProfile.entitlements` 将 `com.apple.security.app-sandbox` 置为 `false`，使 debug/profile 应用可在已处于外层沙盒的进程树中启动；`Release.entitlements` 保持不变。
- 保留 `foundation/data-directory-isolation` 的行为：debug 数据仍写入 `dev/` 子目录，仅基础路径由沙盒容器变为非沙盒的 Application Support 目录，启动日志仍可观测。
- 保留 rebrand（`3ba1b0a`）对 Xcode 工程 `VeneraPC.app` 与 scheme `BuildableName` 的改动，回退 SPM 集成时不丢失。

## Capabilities

### New Capabilities

- `distribution/macos-debug-build-environment`: 规定 macOS debug/profile 构建与启动在受限宿主环境下的可用边界，以及 Release 沙盒、升级兼容与锁文件约束。

### Modified Capabilities

- 无。`foundation/data-directory-isolation` 与 `distribution/release-artifact-hygiene` 的既有规约不变，本 change 不修改其 spec。

## Impact

- 改动文件：`pubspec.yaml`、`macos/Runner.xcodeproj/project.pbxproj`、`macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme`、`macos/Runner/DebugProfile.entitlements`；构建刷新 `macos/Podfile.lock` 中 `FlutterMacOS` 的 SPEC CHECKSUM。
- `pubspec.lock` 零差异（项目铁律）；`Release.entitlements`、bundle id、Dart 源码、`.tl` 与 `assets/translation.json` 均不变。
- 环境侧需重打 pub-cache 热补丁 `~/.pub-cache/hosted/pub.dev/pdfrx_engine-0.4.5/lib/src/native/pdf_file_cache.dart`（368/380/382/392 行 `cache.` → `cache!.`）；该补丁位于用户缓存，不入库。

## Out of Scope

- 不升级/替换 Flutter SDK、不修改 WorkBuddy 或宿主沙盒配置、不要求关闭 SIP 或调整 TCC 权限。
- 不改变 Release 的签名、沙盒、发布产物校验与发布流程。
- 不迁移、复制或清理既有 debug/Release 数据目录与沙盒容器。
- 不为尚不支持 SPM 的插件补写 Swift Package 定义，也不制定 CocoaPods registry 只读（2026-12-02）之后的长期依赖策略；该债务另立 change 跟踪。
- 不在本 change 内归档；归档与合入正式 specs 须在 owner 验收后执行。
