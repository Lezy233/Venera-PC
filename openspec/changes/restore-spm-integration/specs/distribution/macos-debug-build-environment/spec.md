# Spec Delta

## MODIFIED Requirements

### Requirement: macOS 构建不依赖 Swift Package Manager 解析

项目 SHALL 移除 `pubspec.yaml` 的 `flutter.config.enable-swift-package-manager: false`，以 Swift Package Manager 管理 iOS/macOS 原生依赖；pbxproj 与 scheme SHALL 包含 `FlutterGeneratedPluginSwiftPackage` 的引用、target dependency 与 `Run Prepare Flutter Framework Script` pre-action。尚不支持 SwiftPM 的插件 MAY 回退 CocoaPods，项目 SHALL 保留 `macos/Podfile` 与回退路径，MUST NOT 执行 `pod deintegrate`。构建 MAY 触发 `xcodebuild -resolvePackageDependencies`。`VeneraPC.app` 产品名与 `BuildableName` MUST 保持原值。

#### Scenario: 干净 clone 后构建

- **GIVEN** 一个 probe 退出码为 0 的非受限终端中的干净 clone
- **WHEN** 开发者执行 `fvm flutter build macos --debug`
- **THEN** 构建成功产出 `build/macos/Build/Products/Debug/VeneraPC.app`
- **AND** 输出中不包含 `sandbox-exec: sandbox_apply: Operation not permitted`
- **AND** 允许出现 `xcodebuild -resolvePackageDependencies`

#### Scenario: 工程文件不残留 SPM 集成

- **GIVEN** 回归 SPM 后的 Xcode 工程（标题沿用历史命名；本 Scenario 的断言已随 Requirement 语义反转）
- **WHEN** 检视 pbxproj 与 scheme
- **THEN** `FlutterGeneratedPluginSwiftPackage` 的 package 引用、target dependency 与 `Run Prepare Flutter Framework Script` pre-action 均存在且无重复条目
- **AND** `3ba1b0a` 引入的 `VeneraPC.app` 产品名与 `BuildableName` 保持原值

#### Scenario: 仅 podspec 插件的解析

- **GIVEN** 10 个仅随包发布 podspec、未含 `Package.swift` 的 macOS 插件
- **WHEN** 启用 SwiftPM 后执行构建
- **THEN** 交付说明逐项记录各插件为自动转换、回退 CocoaPods 或阻断
- **AND** 未获 SwiftPM 支持的插件不导致静默配置切换

### Requirement: debug/profile 应用可在嵌套沙盒宿主下启动

`fvm flutter run -d macos` SHALL 在**非受限终端**（probe 退出码 0）完成构建、启动、同步并提供 Dart VM Service。外层 Seatbelt 沙盒终端中的 `sandbox-exec` 失败或 debug App Sandbox 崩溃属**已知环境限制，非回归缺陷**，项目 SHALL 在交付说明记录终端类型、退出码、失败阶段、根因与处置，MUST NOT 自动或静默切换 `enable-swift-package-manager`。`DebugProfile.entitlements` 的 `app-sandbox` 取值 SHALL 由独立评估项决定并记录依据，评估前 MUST 保持现值；`Release.entitlements` 的 App Sandbox MUST 保持 `true`。

#### Scenario: 受限终端中执行 flutter run

- **GIVEN** 宿主终端已登记 probe 退出码（标题沿用历史命名；非受限终端为验收环境）
- **WHEN** 开发者执行 `fvm flutter run -d macos`
- **THEN** 在 probe 退出码为 0 的终端出现 `✓ Built build/macos/Build/Products/Debug/VeneraPC.app`、`Syncing files to device macOS` 与 `Flutter run key commands`
- **AND** 应用启动日志包含 `mode=debug`
- **AND** 不产生 `_libsecinit_appsandbox` 崩溃报告

#### Scenario: 数据目录隔离仍然生效

- **GIVEN** debug 应用已启动
- **WHEN** 读取启动日志中的 `dataPath`
- **THEN** 路径以 `dev` 子目录结尾
- **AND** Release 数据目录与升级读取关系不受影响

#### Scenario: 受限终端失败显式处置

- **GIVEN** 宿主进程树已处于外层沙盒且 probe 退出码非 0
- **WHEN** 执行 `fvm flutter build macos --debug` 触发 SwiftPM 嵌套沙盒失败
- **THEN** 交付说明记录该失败为已知环境限制并给出处置路径（非受限终端、隔离 CI runner 或文档化环境检查命令）
- **AND** 验收结论区分「非受限终端通过」与「受限终端受限」两类环境
