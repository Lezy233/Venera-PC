# distribution/macos-debug-build-environment Specification

## Purpose

界定 macOS debug/profile 构建与启动在受限（已存在外层沙盒）宿主环境下的可用边界，同时锁定 Release 沙盒、升级兼容与依赖锁文件不得被改变。

## Requirements

### Requirement: macOS 构建不依赖 Swift Package Manager 解析

项目 SHALL 在 `pubspec.yaml` 的 `flutter.config` 中声明 `enable-swift-package-manager: false`；`macos/Runner.xcodeproj/project.pbxproj` 与 `Runner.xcscheme` MUST NOT 包含 `FlutterGeneratedPluginSwiftPackage` 的 package 引用、Frameworks 条目、product dependency 或 `Run Prepare Flutter Framework Script` pre-action。macOS 构建 SHALL 通过 CocoaPods 解析插件依赖，MUST NOT 触发 `xcodebuild -resolvePackageDependencies`。

#### Scenario: 干净 clone 后构建

- **GIVEN** 一个已存在外层 Seatbelt 沙盒的终端环境
- **WHEN** 开发者执行 `fvm flutter build macos --debug`
- **THEN** 构建成功产出 `build/macos/Build/Products/Debug/VeneraPC.app`
- **AND** 输出中不包含 `sandbox-exec: sandbox_apply: Operation not permitted`

#### Scenario: 工程文件不残留 SPM 集成

- **GIVEN** 回退 SPM 集成后的 Xcode 工程
- **WHEN** 检视 pbxproj 与 scheme
- **THEN** 不存在 `XCLocalSwiftPackageReference`、`XCSwiftPackageProductDependency`、`packageReferences`、`packageProductDependencies` 与 scheme `<PreActions>`
- **AND** `3ba1b0a` 引入的 `VeneraPC.app` 产品名与 `BuildableName` 保持原值

### Requirement: debug/profile 应用可在嵌套沙盒宿主下启动

`macos/Runner/DebugProfile.entitlements` SHALL 将 `com.apple.security.app-sandbox` 设为 `false`；debug/profile 应用 MUST NOT 在启动时因 `SYSCALL_SET_USERLAND_PROFILE` 建立自身沙盒而崩溃。`fvm flutter run -d macos` SHALL 完成构建、启动应用、同步文件并提供 Dart VM Service。

#### Scenario: 受限终端中执行 flutter run

- **GIVEN** 宿主进程树已处于外层沙盒
- **WHEN** 开发者执行 `fvm flutter run -d macos`
- **THEN** 出现 `✓ Built build/macos/Build/Products/Debug/VeneraPC.app`、`Syncing files to device macOS` 与 `Flutter run key commands`
- **AND** 应用启动日志包含 `mode=debug`
- **AND** 不产生 `_libsecinit_appsandbox` 崩溃报告

#### Scenario: 数据目录隔离仍然生效

- **GIVEN** debug 应用已启动且 App Sandbox 关闭
- **WHEN** 读取启动日志中的 `dataPath`
- **THEN** 路径以 `dev` 子目录结尾
- **AND** Release 数据目录与升级读取关系不受影响

### Requirement: Release 沙盒与依赖锁文件约束

`macos/Runner/Release.entitlements` 的 `com.apple.security.app-sandbox` MUST 保持 `true`；bundle id、application id 与 Release 数据目录 MUST NOT 改变；`pubspec.lock` MUST 保持零差异。`macos/Podfile.lock` 只允许因 `flutter clean` 重新生成 `FlutterMacOS.podspec` 而产生的 SPEC CHECKSUM 单行刷新。

#### Scenario: 改动后核对锁文件

- **GIVEN** 本 change 实现完成
- **WHEN** 执行 `git diff pubspec.lock`
- **THEN** 输出为空
- **AND** `git diff macos/Podfile.lock` 仅包含 `FlutterMacOS` checksum 一行变化

### Requirement: 静态分析基线保持

本 change 的改动 MUST NOT 引入新的静态分析问题；`flutter analyze --fatal-infos --fatal-warnings` SHALL 保持 0 项（须先在 `tool/code_audit` 执行 `dart pub get --enforce-lockfile` 以避免 38 项未解析依赖假阳性）。

#### Scenario: 自检

- **GIVEN** `tool/code_audit` 依赖已按 AGENTS.md 准备
- **WHEN** 在项目根执行 `fvm flutter analyze --fatal-infos --fatal-warnings`
- **THEN** 输出 `No issues found!`
