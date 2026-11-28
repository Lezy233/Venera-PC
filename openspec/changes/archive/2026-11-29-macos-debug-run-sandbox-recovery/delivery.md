# Delivery

## 1. 结论

`fvm flutter run -d macos` 已端到端跑通：构建成功、应用启动、文件同步完成、Dart VM Service 就绪。

原始报错不是项目数据隔离改动引起，而是**宿主沙盒不可嵌套**在两个阶段的表现：

| 阶段 | 触发点 | 报错 | 修复 |
|---|---|---|---|
| 构建 | Flutter 3.44+ SPM 集成 → `xcodebuild -resolvePackageDependencies` → SwiftPM 启动 `sandbox-exec` | `sandbox-exec: sandbox_apply: Operation not permitted` | 项目级关闭 SPM + 移除 Xcode SPM 集成 |
| 运行 | debug 应用 `com.apple.security.app-sandbox=true` → `SYSCALL_SET_USERLAND_PROFILE` | `EXC_BREAKPOINT` / `_libsecinit_appsandbox`，Flutter 报 "log reader stopped unexpectedly" | debug/profile 关闭 App Sandbox |

## 2. 误判澄清

- `dev-release-data-isolation`（`0214a77`）：22 个改动文件中**没有 `macos/` 文件**，只改 `lib/foundation/app.dart`（`dev/` 子目录）、CI 脚本与文档。本次成功启动日志 `mode=debug dataPath=.../com.github.lezy233.veneranext/dev` 证明该能力仍正常。
- `DebugProfile.entitlements` 的 App Sandbox：自 `b3a4c61` 项目初始化即存在，不是「前几次修改」；它是运行阶段阻塞，但不是构建报错的原因。
- 真正把 SPM 集成写入仓库的是 `4667dce chore(macos): 提交 Flutter 的 SPM 迁移配置`（2026-10-18）。

## 3. 改动文件

| 文件 | 改动 |
|---|---|
| `pubspec.yaml` | `flutter:` 段新增 `config: enable-swift-package-manager: false`（+2 行） |
| `macos/Runner.xcodeproj/project.pbxproj` | 移除 `FlutterGeneratedPluginSwiftPackage` 相关的 PBXBuildFile / PBXFileReference / Frameworks / Group / `packageProductDependencies` / `packageReferences` 及两个 section（-22 行） |
| `macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme` | 移除 `<PreActions>` 的 `Run Prepare Flutter Framework Script`（-18 行） |
| `macos/Runner/DebugProfile.entitlements` | `com.apple.security.app-sandbox` `true` → `false`（1 行） |
| `macos/Podfile.lock` | `FlutterMacOS` SPEC CHECKSUM 刷新（1 行，`flutter clean` 重新生成 podspec 所致） |

未改动：`pubspec.lock`（零差异）、`macos/Runner/Release.entitlements`、bundle id、Dart 源码、`.tl` 与 `assets/translation.json`、`openspec/specs/` 正式 spec。

环境侧（不入库）：`~/.pub-cache/hosted/pub.dev/pdfrx_engine-0.4.5/lib/src/native/pdf_file_cache.dart` 368/380/382/392 行重打 `cache.` → `cache!.`，备份 `/tmp/pdf_file_cache.dart.bak`。

## 4. 验证记录

| 检查 | 命令 | 结果 |
|---|---|---|
| 构建 | `fvm flutter clean && fvm flutter build macos --debug` | `✓ Built build/macos/Build/Products/Debug/VeneraPC.app` |
| 运行 | `fvm flutter run -d macos` | 应用启动、`Syncing files to device macOS`、`Flutter run key commands`、VM Service `http://127.0.0.1:61316/...` |
| 静态分析 | `fvm dart pub get --enforce-lockfile`（`tool/code_audit`）后 `fvm flutter analyze --fatal-infos --fatal-warnings` | `No issues found!`（0 项，基线保持） |
| 锁文件 | `git diff pubspec.lock` | 空 |
| 工程文件 | `grep` pbxproj / scheme | SPM 引用 0、`<PreActions>` 0、冲突标记 0、`VeneraPC.app` 6 处保留 |
| 数据隔离 | 启动日志 | `mode=debug dataPath=.../com.github.lezy233.veneranext/dev` |

## 5. 局限与后续

- **CocoaPods registry 于 2026-12-02 变为只读**，且 Flutter 官方声明未来将不允许关闭 SPM。本 change 是让受限宿主环境可用的工程取舍，不是长期依赖策略；建议规划者在 BACKLOG 登记「恢复 SPM / 迁移方案」。
- `Failed to foreground app; open returned 1` 是宿主 GUI 置前限制；应用本身已启动并可调试，普通终端下不会出现。
- debug 关闭 App Sandbox 后基础数据路径由沙盒容器变为 `~/Library/Application Support/...`，但 `dev/` 隔离仍生效；Release 沙盒行为未变，发布验收仍须在真实 Release 产物上进行。
- pub-cache 热补丁在缓存被清理后需重打（AGENTS.md 已记录）。
- `openspec` CLI 未在本机安装，工件按 `spec-driven` schema 手工创建并逐项自检；本 change **未归档、未合入正式 specs**，待 owner 验收。
- 规划者需同步 AGENTS.md §4 当前状态计数；本 change 为活动 change。
