# distribution/dependency-strategy-governance Specification

## Purpose

规定 macOS 插件依赖策略的决策、触发条件与验证边界：在保留 Swift Package Manager 长期方向的同时，锁定当前 CocoaPods 基线、锁文件约束与回归 SPM 前必须冻结的验收清单及契约替换要求。

## Requirements

### Requirement: 依赖策略决策记录可追溯

项目 SHALL 维护一份 macOS 插件依赖策略的书面决策记录，MUST 记录 CocoaPods registry 只读时点（2026-12-02）及其确切影响、Flutter 官方 "disabling SwiftPM won't be allowed in the future" 约束、以及已观测到的受限宿主沙盒边界；该记录 SHALL 作为回归 SPM 的唯一触发依据，MUST NOT 由单次构建失败或本地配置漂移隐式触发。

#### Scenario: 核对决策记录

- **GIVEN** 规划型 change `restore-spm-dependency-strategy` 已完成
- **WHEN** 审阅其 proposal、design 与 tasks 工件
- **THEN** 可定位到约束来源与日期、三条候选路径的取舍、以及由 owner 拍板的硬触发条件
- **AND** 记录中明确当前 CocoaPods 基线仍为生效状态

### Requirement: 回归 SPM 前 MUST 完成验证清单与契约替换

回归 SPM 的实施 change SHALL 在改动 `pubspec.yaml` 之前定义并冻结验证清单，覆盖 debug 构建、`fvm flutter run -d macos`、Release 构建与发布产物校验、`pubspec.lock` 零差异、`flutter analyze --fatal-infos --fatal-warnings` 0 项与数据目录隔离不回退；实施 change MUST 同时提交对 `distribution/macos-debug-build-environment` 的 MODIFIED delta，替换其「SHALL 关闭 SPM」要求，MUST NOT 在正式 specs 中留下互相矛盾的两份约束。

#### Scenario: 实施 change 立项检查

- **GIVEN** 某个回归 SPM 的实施 change 被提出
- **WHEN** 审阅其 delta 与 tasks
- **THEN** 存在对上述 capability 的 MODIFIED delta
- **AND** tasks 包含验证清单全部条目与回滚方式

### Requirement: 当前基线与锁文件约束

在本 change 及后续实施 change 生效前，`pubspec.yaml` 的 `flutter.config.enable-swift-package-manager: false` SHALL 保持；`pubspec.lock` MUST 保持零差异；`macos/Podfile.lock` 的变更 MUST 限于构建引起的 `FlutterMacOS` SPEC CHECKSUM 刷新；`macos/Runner/Release.entitlements` 的 App Sandbox MUST 保持 `true`。

#### Scenario: 工作区核对

- **GIVEN** 本规划型 change 处于活动状态
- **WHEN** 执行 `git diff pubspec.yaml pubspec.lock macos/Runner/Release.entitlements`
- **THEN** 输出为空
- **AND** `git status` 中不存在由本 change 引起的 `lib/`、`test/` 或 Xcode 工程改动

### Requirement: 受限宿主处置显式化

回归 SPM 后，已存在外层 Seatbelt 沙盒的终端中若重现 `sandbox-exec: sandbox_apply: Operation not permitted` 或 debug App Sandbox 崩溃，项目 SHALL 在交付说明中记录失败原因与显式处置（非受限终端、隔离 CI runner 或文档化环境检查），MUST NOT 以静默切换配置掩盖，也 MUST NOT 将其计为回归缺陷而回退已验收的功能。

#### Scenario: 受限终端构建失败

- **GIVEN** 回归 SPM 后宿主进程树仍带外层沙盒
- **WHEN** 执行 `fvm flutter build macos --debug` 触发 SwiftPM 嵌套沙盒失败
- **THEN** 交付说明记录该失败为已知环境限制并给出处置路径
- **AND** 验收结论区分「非受限终端通过」与「受限终端受限」两类环境
