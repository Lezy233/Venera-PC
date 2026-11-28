# 决策记录：macOS 插件依赖策略

> 所属 change：`restore-spm-dependency-strategy`（规划型）
> 查证日期：**2026-11-29**（本地 GMT+8）
> 编写角色：规划者（architect）
> 状态：**1.1 / 1.2 / 1.3 / 2.1 / 2.2 已完成**（owner 于 2026-11-29 04:24 拍板）；2.3 / 3.x / 4.x 待后续
> owner 决策：**目标路径 B（回归 SPM）为长期方向**；触发条件确认原表述。按 design.md D3，四条触发条件当前均未满足，故**当前生效基线仍为 A（CocoaPods）**，B 的实施由后续实施 change 承担、排期须 owner 确认。详见 §6。
> 边界：本记录不含工程改动。`pubspec.yaml`、`pubspec.lock`、`macos/` 全程零差异；不恢复 SPM 集成；不执行 `openspec archive`；提交与归档待 owner 单独授权。

---

## 1. 事实核对（tasks 1.1）

### 1.1 CocoaPods trunk 只读公告（一手来源）

| 项 | 内容 |
|---|---|
| 来源 URL | https://blog.cocoapods.org/CocoaPods-Specs-Repo/ |
| 标题 / 作者 | *CocoaPods Trunk Read-only Plan* / Orta Therox |
| 发布日期 | **2024-11-30**；**2025-05 更新**（新增屏蔽 `prepare_command` 字段） |
| 查证日期 | 2026-11-29 |

**原文要点（逐字引用）**

- TLDR: "In two years we plan to turn CocoaPods trunk to be read-only. At that point, **no new versions or pods will be added to trunk**."（2024-11-30 原文，注：作者标注该文 2025-05 有更新）
- "Infrastructure like the Specs repo and the CDN would still operate as long as GitHub and jsDelivr continue to exist ... **This will keep all existing builds working**."
- "**Making the switch will not break builds for people using CocoaPods in 2026 onwards**, but at that point, you're not getting any more updates to dependencies which come though CocoaPods trunk."
- "This shouldn't affect people who use CocoaPods with their own specs repos, or have all of their dependencies vendored."
- 时间线末项：「**December 2nd 2026** — I will switch trunk to **not accept new Podspecs permanently**.」
- 免责："These dates are not set in stone ... I don't think I'm amenable to moving it forwards, but within reason there's space for backwards."

**确切影响判定**

1. 只读 = **服务端拒绝新 Podspec / 新版本推送**（`POST /api/v1/pods` 停止工作），**不是关闭已发布版本的解析**。
2. 已发布版本持续可解析，依赖 Specs repo + CDN（GitHub / jsDelivr）继续运行；生效前提是这两项基础设施仍可用。
3. 真正受限的是**新增插件或升级依赖版本**：trunk 不再接收新版本，锁定在旧版本的依赖无法获得更新与安全修复。
4. 时间线另有 2026-11-02~06 的只读测试运行；官方明确日期可能**后移、不会前移**。

**对本项目 proposal 表述的修正建议**：proposal §Why 中「当前已提交的 `macos/Podfile.lock` 短期可解析」宜精确化为「已锁定版本长期仍可解析（Specs repo/CDN 存续期间），只读不会立即破坏构建」；design.md「期限风险」中的「不宜仅凭预告推断构建会立即失效」经本次核对**已证实**。

### 1.2 Flutter "disabling SwiftPM won't be allowed in the future"（一手来源）

| 项 | 内容 |
|---|---|
| 出处 URL | https://docs.flutter.dev/packages-and-plugins/swift-package-manager/for-app-developers#how-to-turn-off-swift-package-manager |
| 章节 | *How to turn off Swift Package Manager* |
| 查证日期 | 2026-11-29 |

**原句**："In general, don't do this. Remember that the CocoaPods registry becomes read-only on December 2, 2026 and **disabling SwiftPM won't be allowed in the future**."

同页 Note："**As of the 3.44 release, Flutter uses Swift Package Manager** to manage iOS and macOS native dependencies. **Flutter continues to support CocoaPods in maintenance mode**, however, the CocoaPods registry permanently becomes read-only on December 2, 2026."

**补充一手来源**

| 项 | 内容 |
|---|---|
| URL | https://flutter.dev/blog/saying-goodbye-to-cocoapods-swift-package-manager-is-soon-the-default-in-flutter |
| 标题 / 作者 / 日期 | *Saying goodbye to CocoaPods: Swift Package Manager is soon the default in Flutter!* / Jenn Magder / **2026-04-30** |

关键措辞："Starting with the next stable Flutter release, **3.44**, SwiftPM replaces CocoaPods as the default dependency manager"；"CocoaPods is officially in maintenance mode"；"While existing builds will still work, no new versions or pods will be added to the trunk after this date"；"**Because CocoaPods support will eventually be removed entirely**"；"If SwiftPM causes a breaking issue, you can **temporarily disable** it"（`enable-swift-package-manager: false`）；"help us resolve the issue **before CocoaPods is completely removed**"。

**版本事实与目标版本判定**

- **3.44**：SwiftPM 成为默认依赖管理器（已生效）。项目当前 `flutter: 3.47.7` 已高于该版本，关闭开关在 3.47.7 上仍受支持且已由前次 change 端到端验证可用。
- **3.50.0**：官方发布说明 https://docs.flutter.dev/release/release-notes/release-notes-3.50.0 的 iOS 分类含条目 *"Warn when SwiftPM is disabled"*（PR [188695](https://github.com/flutter/flutter/pull/188695)，作者 muradhossin）。该条目**未写明警告作用于每条 CLI 命令**，也**未给出**移除 opt-out 开关或 CocoaPods fallback 的具体版本与时间表。
- **结论：官方一手来源未给出「不允许关闭 SPM」的具体目标版本**，仅有 "in the future" / "eventually" / "before CocoaPods is completely removed" 等无限期表述。因此 design.md D3 触发条件 1 的判定依据必须是**实际升级后开关是否失效**，不能按某个预告版本号预设。
- 二手线索（**未经一手证实，仅作观察项，不作为决策依据**）：多篇中文/英文二手文章称「3.50 起关闭 SwiftPM 会在每条 CLI 命令打印警告，后续将移除开关与 CocoaPods 回退」（例：https://www.cnblogs.com/developer-laoliu/articles/23770463 、https://gamesinflutter.com/news/cocoapods-trunk-read-only-december-swiftpm-checklist ）。官方 3.50.0 release notes 只确认「有警告」，未确认作用范围与移除排期。

---

## 2. 依赖盘点（tasks 1.2）

### 2.1 基线文件（只读核对，2026-11-29）

| 文件 | 事实 |
|---|---|
| `pubspec.yaml` | 第 99–101 行 `flutter: config: enable-swift-package-manager: false`；`flutter: 3.47.7`；`version: 1.19.0+235` |
| `macos/Podfile` | Flutter 标准模板：`flutter_macos_podfile_setup` + `flutter_install_all_macos_pods`；**无手工 pod 条目**。唯一自定义为 `post_install` 将 `MACOSX_DEPLOYMENT_TARGET` 统一为 `12.0`（注释：Xcode 27 不支持低于 12.0，而 podspecs 仍声明旧目标） |
| `macos/Podfile.lock` | `COCOAPODS: 1.17.0`；`PODFILE CHECKSUM: 4614315eb87d4940a742c659a4efb8d562d1afe6`；PODS 28 项、DEPENDENCIES 24 项、SPEC CHECKSUMS 25 项；`FlutterMacOS: c232990155153907050900a2e175c7773903ba4e`（即 design 所述单行 checksum 刷新） |
| Xcode SPM 集成 | 在 `macos/` 下检索 `FlutterGeneratedPluginSwiftPackage` / `XCRemoteSwiftPackageReference` / `XCSwiftPackageProductDependency` / `packageReferences` / `Package.swift`：**0 命中**，确认 `4667dce` 已回退 |
| `4667dce` | `chore(macos): 提交 Flutter 的 SPM 迁移配置`，仅改 `project.pbxproj`(+22) 与 `Runner.xcscheme`(+19)，共 41 行新增；回归时改动集合可精确定位 |

### 2.2 解析路径：trunk 依赖仅 2 个（关键发现）

`Podfile.lock` 的 `SPEC REPOS: trunk:` 仅列出 **OrderedSet 6.0.3** 与 **sqlite3 3.52.0**：

- `OrderedSet (~> 6.0.3)` 由 `flutter_inappwebview_macos` 引入；
- `sqlite3 (~> 3.52.0)`（含 common/dbstatvtab/fts5/math/perf-threadsafe/rtree/session subspec）由 `sqlite3_flutter_libs` 引入。

其余 23 个插件依赖及 `FlutterMacOS` 全部登记在 `EXTERNAL SOURCES` 的 `:path:`，指向 `Flutter/ephemeral/.symlinks/plugins/...` 下**插件自带的 podspec**，**不经过 trunk registry**。

**推论**：2026-12-02 只读对当前基线的直接冲击**很小**——已锁定版本仍可解析，且 21/23 的插件解析不经 trunk。风险集中在 (a) 未来新增插件或升级 `sqlite3` / `OrderedSet` 版本，(b) 需要某个 trunk pod 的安全修复，(c) GitHub/jsDelivr CDN 可用性。这与 proposal 「新增插件或版本升级时的依赖解析可能受阻」一致，但应明确**不是构建立即失效**。

### 2.3 插件 SPM 支持矩阵

盘点方式：跟随 `macos/Flutter/ephemeral/.symlinks/plugins/*` 符号链接，检索各插件 `macos/` 或 `darwin/` 目录下是否随包发布 `Package.swift` 与 `*.podspec`。共 **23 个插件**。

| 类别 | 数量 | 插件 |
|---|---:|---|
| 同时具备 `Package.swift` 与 podspec（双支持） | **13** | `app_links`、`battery_plus`、`device_info_plus`、`dynamic_color`、`file_selector_macos`、`local_auth_darwin`、`path_provider_foundation`、`pdfium_flutter`、`screen_retriever_macos`、`share_plus`、`sqlite3_flutter_libs`、`url_launcher_macos`、`window_manager` |
| 仅 podspec（未随包发布 `Package.swift`） | **10** | `desktop_webview_window`、`flutter_7zip`、`flutter_inappwebview_macos`、`flutter_memory_info`、`flutter_qjs`、`irondash_engine_context`、`lodepng_flutter`、`rhttp`、`super_native_extensions`、`zip_flutter` |
| 仅 Swift Package 定义（无 podspec） | **0** | — |

**判读与限制**

- 当前**不存在**「只提供 Swift Package 定义」的插件，故 D3 触发条件 3（新增/升级插件只提供 Swift Package 定义、CocoaPods 无法解析）**当前未满足**。
- 10 个仅 podspec 的插件是回归 SPM 的主要成本项。官方 app-developers 文档明确："Flutter falls back to CocoaPods for dependencies that don't yet support Swift Package Manager"；插件作者文档要求 "Flutter plugins should support *both* Swift Package Manager and CocoaPods until further notice"。
- **本盘点为静态文件检查，不等于实机构建验证**。Flutter 工具链在启用 SwiftPM 时会生成 `FlutterGeneratedPluginSwiftPackage`；这些插件在 SPM 路径下究竟是自动转换还是回退 CocoaPods，须由后续实施 change 在非受限终端实测，本规划 change 不下结论。

---

## 3. 环境矩阵（tasks 1.3）

判定依据（tasks 1.3 指定）：`sandbox-exec -p '(version 1)(allow default)' /usr/bin/true` 的退出码。嵌套 `sandbox-exec` 被拒（非零退出）表明宿主进程树已带外层 Seatbelt 沙盒。

| 环境 | 判定方式 | 结果与退出码 | 外层沙盒 | debug build / run 可用性 |
|---|---|---|---|---|
| **WorkBuddy 内置终端**（本次执行环境） | 本地实测 | `sandbox-exec: sandbox_apply: Operation not permitted`，**exit 71** | **是** | 当前 CocoaPods 基线已由 `macos-debug-run-sandbox-recovery`（2026-11-29 归档）端到端验证可用；**本次未重跑构建**。回归 SPM 后预期重现 SwiftPM 清单解析的嵌套 `sandbox-exec` 失败 |
| **CI runner** | 配置核对（`.github/workflows/build.yml:152`、`analyze.yml:19`） | GitHub-hosted `macos-15`；workflow 中无 `sandbox-exec`、无 SwiftPM 开关注入；macOS job 执行 `flutter pub get --enforce-lockfile` → `patch_pdfrx_engine.py` → `flutter build macos --release`；Flutter 取 `channel: stable` + `flutter-version-file: pubspec.yaml`（3.47.7），Xcode 16.4 | **配置层面未见外层沙盒注入**（未实机 probe） | CI 侧 Release 构建流程已存在；**probe 实机值待实施 change 在 CI 补测**，不得由配置推断为「非受限」 |
| **owner 日常终端（VSCode 内置终端）** | owner 于 2026-11-29 04:31 在本机实机执行 probe 并回报 | **`exit=0`** | **否**（无外层沙盒） | 满足 tasks 3.1「非受限终端」的执行环境要求；回归 SPM 的 debug build / run 应在此终端验证，并逐次记录终端类型与 probe 退出码 |

**环境差异结论（2026-11-29 04:31 更新）**：同一台机器上两类内置终端结果相反——WorkBuddy 内置终端 `exit=71`、VSCode 内置终端 `exit=0`，证明外层 Seatbelt 沙盒是 **WorkBuddy 会话特有**，不是系统全局限制。因此：

- 受限宿主属工具侧环境，不构成 owner 日常开发与 CI 的验收约束；
- 但 design.md D4 要求失败显式化：任何在 WorkBuddy 内置终端执行 SPM 构建时的失败仍 MUST 记录原因，MUST NOT 静默切换配置；
- 每次验证 MUST 同时记录「终端类型 + probe 退出码」，否则结果不可比（design.md Risks 的「环境差异风险」由此部分收敛，但记录要求不取消）；
- `exit=0` **仅证明无外层沙盒，不保证回归 SPM 后构建成功**：10 个仅 podspec 插件的 SPM 支持与 `DebugProfile.entitlements` 的 App Sandbox 仍是两个独立评估项（design D4、tasks 3.2）。

**probe 命令（供 CI 补测）**

```sh
sandbox-exec -p '(version 1)(allow default)' /usr/bin/true; echo "exit=$?"
```

- `exit=0` → 无外层沙盒（可作为回归 SPM 的验收环境）；
- `exit≠0`（如 `71`）→ 存在外层沙盒，回归 SPM 的 debug 启动失败属已知环境限制。

**关联注意**：`DebugProfile.entitlements` 的 App Sandbox 关闭与 SPM **相互正交**（design.md D4）；即使 SPM 回归，运行阶段的嵌套沙盒崩溃仍会独立复现，须单列评估。

---

## 4. 触发条件现状（tasks 2.1，owner 已确认；2026-11-29 04:31 判定更新）

| D3 条件 | 可判定事实 | 当前是否满足 |
|---|---|---|
| 1. Flutter 升级到不再允许 `enable-swift-package-manager: false` 的版本 | 当前 3.47.7，关闭开关实测可用；官方**未给出**移除开关的具体版本；3.50.0 仅新增「SwiftPM disabled 时警告」 | **否**（但升级至 3.50 会出现警告，非硬失败） |
| 2. CocoaPods 解析在干净 clone / CI 上实际失败 | 只读公告明确「已有构建仍正常」；`Podfile.lock` trunk 依赖仅 2 个已锁定版本；CI 未报告解析失败 | **否**（预告 ≠ 实际失败） |
| 3. 新增/升级插件只提供 Swift Package 定义 | 23 个 macOS 插件中「仅 SPM」= 0 个 | **否** |
| 4. owner 日常开发与 CI 全部迁移到非受限终端/runner | owner 日常开发终端（VSCode 内置）实机 probe `exit=0` → 非受限；CI `macos-15` 配置层面未见沙盒注入，但**未实机 probe** | **部分满足**：owner 侧成立，CI 侧待补测；条件整体仍不成立，不得据此触发实施 change 排期 |

**判定说明**：条件 4 原文要求「owner 日常开发与 CI **全部**」非受限，属合取条件；owner 侧单项成立不足以判定触发。CI 侧 probe 仍须在实施 change 阶段补测并经 owner 确认。其余三条维持 04:24 owner 确认的「否」。

---

## 5. 路径对照（tasks 2.2 材料；owner 已选定 B，见 §6）

| 路径 | 收益 | 成本 / 风险 | 回滚成本 |
|---|---|---|---|
| **A. 维持 CocoaPods**（design 当前推荐的短期基线） | 零迁移成本；受限宿主可用；已端到端验证；只读后已锁定版本持续可解析 | trunk 不再接收新版本 → `sqlite3` / `OrderedSet` 及新增插件的升级与安全修复受限；Flutter 3.50+ 关闭 SPM 会持续告警，未来某版本可能失效；与官方长期方向相悖 | **最低**：无需回滚，保持现状 |
| **B. 回归 SPM**（长期方向） | 与 Flutter 官方方向一致；摆脱 CocoaPods 生命周期 | 需恢复 `4667dce` 的 pbxproj/scheme 集成并移除开关；10 个仅 podspec 插件需逐个实测是否回退 CocoaPods；受限宿主重现 `sandbox-exec` 失败与 debug App Sandbox 崩溃；须同步提交对 `distribution/macos-debug-build-environment` 的 MODIFIED delta，否则正式 specs 出现矛盾约束 | **中**：`git revert` 实施 change 提交 + 恢复 `enable-swift-package-manager: false` + `flutter clean` + 重跑 CocoaPods 解析；还要撤回正式 spec 的 MODIFIED delta |
| **C. 按环境双轨**（design 标注不推荐） | 兼顾受限宿主与 CI | 两套工程状态与锁文件；Flutter 无官方环境级开关；配置漂移与维护成本最高；验证矩阵翻倍 | **最高**：两套状态均需维护与验证，回滚需同时收敛 |

**附：契约冲突检查项**——若选 B，实施 change MUST 同时提交对 `distribution/macos-debug-build-environment` 的 MODIFIED delta，替换其「SHALL 关闭 SPM」要求（design.md D1 / D3、spec Requirement 2）。

---

## 6. owner 决策记录（2026-11-29 04:24）

| 决策项 | owner 结论 | 落地含义 |
|---|---|---|
| 2.1 触发条件 | **确认** D3 四条原表述与当前判定（1/2/3 否、4 未可判定） | 不修订条件 1；后续判定以实际升级后 `enable-swift-package-manager: false` 是否失效为准，不预设官方版本号 |
| 2.2 目标路径 | **B 回归 SPM**（长期方向） | 未选 C，无需双轨防漂移方案；本记录据此成为回归 SPM 的唯一触发依据（spec Requirement 1） |
| 1.3 环境补测 | **owner 侧已回报**（2026-11-29 04:31） | owner 日常开发终端（VSCode 内置）probe `exit=0` → 非受限；CI 侧 probe 与补测授权仍待定 |
| 条件 4 判定更新（04:31） | owner 回报 `exit=0` | 由「未可判定」改为**部分满足**：owner 侧成立、CI 侧待补测；四条触发条件整体仍未成立（见 §4） |

**关键边界（依据 design.md D3）**：选定 B 为长期目标路径**不等于**立即回归 SPM。D3 规定「在触发条件成立前，路径 A MUST 保持」，且当前四条触发条件仍未（完全）满足，因此：

- 当前生效基线仍为 A（CocoaPods）；`pubspec.yaml` 的关闭开关、`macos/` 工程状态、`Podfile.lock` 一律不动；
- B 的实施由后续实施 change 承担，排期须 owner 确认，不得由单次构建失败或本地配置漂移隐式触发，亦不得由单次 probe 成功隐式触发；
- 实施 change MUST 同时提交对 `distribution/macos-debug-build-environment` 的 MODIFIED delta，替换其「SHALL 关闭 SPM」要求，避免正式 specs 出现矛盾约束；
- 本 change 仍为规划型，不执行 `openspec archive`，不提交（提交与归档待 owner 单独授权）。

**时点说明**：拍板已早于 2026-12-02 完成。基于 §1 核对，该日期**不会**导致构建失效，故无需以「抢救构建」为由紧急回归 SPM。

**验证环境（04:31 已具备）**：owner 的 VSCode 内置终端 `exit=0`，可作为 tasks 3.1 验证清单中「非受限终端」的执行环境；每次验证 MUST 记录终端类型与 probe 退出码。WorkBuddy 内置终端 `exit=71` 属工具侧受限环境，其构建失败须按 design D4 显式记录、不得静默切换配置。

**待补项 / 待授权项**：

1. CI `macos-15` runner 实机执行 §3 probe（配置层面未见沙盒注入但不可推断）；是否授权在实施 change 阶段补测；
2. 条件 4 是否按「CI 补测通过 + owner 确认」后判定成立，并由 owner 决定是否启动实施 change 排期；
3. 2.3 / 3.1 / 3.2 的规划收尾与 3.3 另立实施 change，均待 owner 指令；提交与归档待单独授权。

---

## 7. 边界声明

- 本记录为规划工件，不含实现代码、不含构建或 GUI 验收结论。tasks 2.3 / 3.1 / 3.2 的产出另见 `implementation-contract.md`（改动集合与回滚、冻结验证清单、受限宿主处置、`DebugProfile.entitlements` 独立评估），本记录不重复其内容；两文件共同构成后续实施 change 的输入。
- 未修改 `pubspec.yaml`、`pubspec.lock`、`macos/` 下任何文件；未恢复 SPM 集成；未执行 `openspec archive`。
- `pdfrx_engine-0.4.5` pub-cache 热补丁属用户缓存、不入库，回归 SPM 时不得误判为依赖策略问题（design.md D5）。
- S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机证据仍为既有债务，回归 SPM 的验收清单不得将其计为已通过（design.md Risks）。
