# Design

## Context

宿主（WorkBuddy 内置终端）以 macOS Seatbelt 沙盒包裹所有子命令，环境变量 `SANDBOX_CENTER_IPC_ADDRESS` 与 PATH 中的 `sandbox-center-runtime-kit/shim` 可佐证。macOS 沙盒不可嵌套：

- **构建阶段**：Flutter 3.44+ 默认启用 SPM，`flutter build/run` 会调用 `xcodebuild` 解析 `FlutterGeneratedPluginSwiftPackage`；SwiftPM 编译 `Package.swift` 清单时启动自己的 `sandbox-exec`，被外层沙盒拒绝 → `sandbox-exec: sandbox_apply: Operation not permitted`。
- **运行阶段**：debug 应用带 `com.apple.security.app-sandbox=true`，启动时要通过 `SYSCALL_SET_USERLAND_PROFILE` 建立自身沙盒；在外层沙盒进程树下同样被拒绝 → `EXC_BREAKPOINT` / `_libsecinit_appsandbox` 崩溃 → Flutter 报 "log reader stopped unexpectedly"。

已排除的无关因素：Flutter 3.47.7 与 `.fvmrc` 一致、Xcode 27.2、macOS 27.2.1 版本匹配；`dev-release-data-isolation` 无 `macos/` 改动；`SWIFTPM_DISABLE_SANDBOX=1` 无效；全局 `flutter config --no-enable-swift-package-manager` 单独使用也无效，因为 pbxproj 中的 `XCLocalSwiftPackageReference` 仍会让 `xcodebuild -list` 触发包解析。

## Goals / Non-Goals

**Goals:**

- 让干净 clone 的 macOS debug 构建在受限宿主环境下成功编译并启动。
- 让修复对所有贡献者生效（写入仓库，而非仅本机 `flutter config`）。
- 保持 Release 行为、`pubspec.lock` 与既有数据目录隔离能力不变。

**Non-Goals:**

- 不改变宿主沙盒配置；不改变 Flutter 版本；不引入新的依赖管理后端。

## Decisions

### 1. 项目级关闭 SPM，而非全局配置

采用 Flutter 官方文档给出的 `pubspec.yaml` 写法：

```yaml
flutter:
  config:
    enable-swift-package-manager: false
```

理由：写入仓库后对所有贡献者与 CI 生效，且不会污染用户机器上的其他 Flutter 项目；全局 `flutter config` 只影响当前用户，换机器即失效。

### 2. 完整移除 Xcode SPM 集成，而不仅是关闭开关

官方文档明确「关闭 SPM 后 SwiftPM 仍集成在工程中」。实测仅关闭开关时 `xcodebuild -list` 仍会解析包并失败。因此按 `4667dce` 的补丁做**精确逆向**：

- pbxproj：移除 `PBXBuildFile`/`PBXFileReference` 条目、Frameworks 与 Flutter Group 中的引用、Runner target 的 `packageProductDependencies`、PBXProject 的 `packageReferences`，以及 `XCLocalSwiftPackageReference` / `XCSwiftPackageProductDependency` 两个 section（共 22 行）。
- scheme：移除 `<PreActions>` 中的 `Run Prepare Flutter Framework Script`（18 行）。
- 用 `git apply -R --3way` 回退，保留 `3ba1b0a` rebrand 的 `VeneraPC.app` / `BuildableName` 改动；scheme 的一处三方合并冲突手工解决，无冲突标记残留。

### 3. 仅 debug/profile 关闭 App Sandbox

`DebugProfile.entitlements` 的 `com.apple.security.app-sandbox` 置为 `false`；`Release.entitlements` 保持 `true`。

理由：崩溃只在嵌套沙盒进程树下的 debug 启动出现；Release 需要沙盒用于分发与升级兼容，且 Release 通常由正常终端/归档流程构建。关闭 debug 沙盒后基础数据路径由容器切到 `~/Library/Application Support/com.github.lezy233.veneranext`，但 `dev/` 子目录隔离仍生效（已由启动日志验证），与 `foundation/data-directory-isolation` 的设计意图一致。

### 4. 重打 pub-cache 热补丁

`flutter clean` 后 `pdfrx_engine-0.4.5` 的 null-safety 编译错误复现。按 AGENTS.md 的环境要点重打 368/380/382/392 行 `cache.` → `cache!.`，并在 `/tmp/pdf_file_cache.dart.bak` 留备份。该补丁位于用户 pub-cache，不入库；缓存被清理后需重打。

## Risks / Trade-offs

- **[CocoaPods registry 于 2026-12-02 变为只读]** → 本 change 使 macOS 依赖回到 CocoaPods。当前 `macos/Podfile.lock` 已提交且可解析，短期可用；长期需要迁移到 SPM 或改用其他方案，已在 Out of Scope 登记为后续 change。
- **[Flutter 未来版本不允许关闭 SPM]** → 官方警告 "disabling SwiftPM won't be allowed in the future"。升级 Flutter 前必须重新评估本 change；建议在 BACKLOG 登记。
- **[debug 与 Release 沙盒行为不一致]** → debug 数据落到非沙盒路径，可能在本地掩盖沙盒权限相关问题；Release 验收仍须在带沙盒的真实产物上进行，发布验收清单不变。
- **[`Podfile.lock` checksum 刷新]** → `flutter clean` 重新生成 `FlutterMacOS.podspec`，checksum 由 `d0db08dd…` 变为 `c2329901…`；该单行刷新随 change 提交，避免后续每次构建工作区变脏。
- **[受限终端仍无法置前窗口]** → 运行时出现 `Failed to foreground app; open returned 1` 警告，属于宿主 GUI 限制；应用已成功启动并提供 Dart VM Service，不影响构建与调试连接。

## Migration Plan

1. 合入后开发者执行一次 `fvm flutter clean && fvm flutter run -d macos`；首次会 `pod install` 并刷新 `Podfile.lock`（已随 change 同步）。
2. 若 pub-cache 被清理，按 AGENTS.md 重打 `pdfrx_engine` 热补丁。
3. Release 构建与发布流程不变；owner 在普通终端复核一次 `flutter run -d macos` 与 Release 产物后验收归档。

## Rollback Plan

- `git revert` 本 change 的实现提交即可恢复 SPM 集成与 debug App Sandbox。
- 若宿主环境无外层沙盒且希望回到 SPM：删除 `pubspec.yaml` 的 `flutter.config` 段、`git revert` 回退 pbxproj/scheme/entitlements，再 `flutter clean && flutter build macos --debug` 让 Flutter 自动重新迁移 SPM。
