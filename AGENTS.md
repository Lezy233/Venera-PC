# AGENTS.md — Venera-PC 多 agent 协作入口

> 任何 agent（Kimi Code / dsh / 其他）在本仓库开局的**第一份必读文件**。
> 读完本文后按「最小阅读清单」继续，不要全库探索。

## 1. 项目一句话

Venera-PC 是 PC 优先的独立 Flutter 漫画阅读器（仓库 `Lezy233/Venera-PC`），
桌面（Windows/macOS/Linux）为设计中心，移动端可用但不再是设计中心。

## 2. 角色路由（开局先确认你是谁）

| 角色 | 承担者 | 职责 | 禁区 |
|------|--------|------|------|
| **规划者** | codex「architect」（pane w4:p1） | 写 proposal/spec/design/tasks；驱动 executor 派活与验收；维护 BACKLOG/ROADMAP/design-spec.md；owner 验收后归档推送 | 不写实现代码、不做实现 debug |
| **执行者** | codex「executor」（pane w4:p2） | 按 change 的 tasks.md 逐个实现并勾选；flutter analyze 自检；交付说明 | 不得改 proposal/spec/design、design-spec.md、openspec/specs/ 下正式 spec；发现契约冲突须停止并报告 architect，不自行改契约；**architect 批准前不得提交** |
| **验收人** | owner（人类） | 最终人工验收；验收通过后才归档 | — |

协作闭环（architect 驱动）：① architect 派活 `herdr agent prompt executor "<任务全文>"`（工件以 HEAD 为准、含硬规则清单）；② 读交付 `herdr agent read executor --source recent-unwrapped`；③ architect **独立复核**（复跑 analyze 计数、复跑新增测试与相关回归、tasks 勾选、受保护文件零 diff、抽查 GUI 截图）后判「符合/不符合」，批准时给提交信息；不符合带 spec 依据打回；④ executor blocked（审批/提问）时 architect 读屏判断：只读审批用 send-keys 批，设计取舍类问题转 owner 拍板；⑤ 完成一个 change 后 architect 向 owner 交付报告 + 验收路径建议，owner 说「验收通过，归档推送」后 architect 执行 archive + 三文件同步 + push。

## 3. 硬规则（踩过坑，勿重蹈）

- **`pubspec.lock` 禁止重新生成**（项目铁律；flutter pub upgrade/add 会动它，动完必须还原）。
- 新 UI 文案必须走 `.tl` 翻译系统，并在 `assets/translation.json` 补 **zh_CN 和 zh_TW** 词条。
- `flutter analyze --fatal-infos --fatal-warnings` 基线 = **0 项**（ci-quality-gate-recovery 已修复原 50 项）。本地跑前先在 `tool/code_audit` 执行 `dart pub get --enforce-lockfile`，否则会出现 38 项未解析依赖假阳性；交付标准 = 保持 0，不得新增。
- **环境要点**：Flutter 走 fvm 3.47.7（.fvmrc）；跑 fvm 前 `export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897`；pub-cache 热补丁 `~/.pub-cache/hosted/pub.dev/pdfrx_engine-0.4.5/lib/src/native/pdf_file_cache.dart` 368/380/382/392 行 `cache.`→`cache!.`（被清需重打）；GUI 验证 `DISPLAY=:1` 用隔离数据目录，截图只留 /tmp。
- **阅读器深色例外已彻底移除**（owner 2026-10-20 决定）：阅读器 chrome 跟随应用当前主题，任何 change 不得重新引入深色沉浸例外。
- 设计方向 = **现代极简**：浅色内容区 + 浅色壳，动态取色为唯一强调色来源，层级靠留白与 1px 分隔线。深色内容区主题是二期。
- 每完成一个任务**立即**在 tasks.md 勾选 `[x]` 并写备注，不批量补勾。
- **图片提交规则**（owner 2026-10-21）：界面截图一律不提交（已在 .gitignore 忽略 png/jpg/jpeg/gif/webp/bmp）。例外：README/app 资产等确需入库的图片，须在提交信息中特殊说明并 `git add -f`。GUI 走查截证留在本地或 change 目录但不入库。
- 交接介质是**仓库文件 + git**，不是对话历史；每个 change 开新会话执行（省 token），开局读本文件 + 对应 change 目录即可。

## 4. 当前状态（规划者维护，执行前核对）

**2026-12-07 状态（覆盖下方历史；两个已验收 change 已逐个归档并 push）**：owner 指令逐个归档两个已验收 change，两个均完成。① `aggregated-search-source-collapse` tasks **20/20**，归档 `archive/2026-12-07-aggregated-search-source-collapse`，新 capability `search/aggregate-source-collapse` 6 条 Requirement 合入正式 specs。② `source-author-from-title` tasks **16/16**，归档 `archive/2026-12-07-source-author-from-title`，新 capability `comics/source-author-attribution` 4 条 Requirement 合入正式 specs。两项 5.1 / 5.2 均按 owner 结论勾选并备注「owner 实机验收通过 2026-12-07」。终态：`validate --specs --strict` **36 passed / 0 failed**；归档 **35**、正式 specs **36**、活动 change **5**（按 `openspec/changes/` 实际剩余目录计：bookshelf-hover-preview、jump-to-page-keyboard、reader-skip-first-page-selection、workspace-navigation-history、workspace-tab-management；不沿用旧 0）。门禁：`flutter analyze --no-pub --fatal-infos --fatal-warnings` 0 项、`git diff --check` 干净、`pubspec.lock` 零差异；专项测试全绿 0 skip（`aggregated_search_source_collapse_test` + `workspace_aggregate_state_test` 10/10、`source_author_rules_test` 25/25、`favorite_item_author_test` + `favorite_metadata_author_test` + `follow_updates_test` 17/17）。注：设 `https_proxy` 时必须同时设 `no_proxy=127.0.0.1,localhost`，否则 flutter test 本地监听端口连不上（表现为 load 失败）。已知契约歧义（未改 spec、未改实现）：`wnacg` 样本 `[遊戲CG][NEKOPARA After][有碼]` 首组是作品名，但现规则「首个非黑名单括号组」会解析为 `NEKOPARA After`，已登记到 `BACKLOG.md` 待 owner 裁定。

**2026-11-29 深夜状态（覆盖下方历史；#26 已实施归档推送，活动 change 清零）**：owner 指令「push 并归档」。`restore-spm-integration`（#26）实施完成 **21/21** 并归档至 `openspec/changes/archive/2026-11-29-restore-spm-integration/`，delta `distribution/macos-debug-build-environment` 2 条 MODIFIED 合入正式 specs（`validate --specs --strict` 34 passed）；归档 **33**、正式 specs **34**、活动 change **0**。提交链：`9c071a6`（debug/profile App Sandbox 恢复 true，§E 单独提交）→ `f6ab942`（A1–A3 + `Podfile.lock` 剪枝入库）→ `11b164b`（openspec 三件套终态）→ 归档+三文件同步批，全部 push `origin/main`。C1–C15 全部通过（非受限终端 probe=0 实机复核；C15 owner 实机 ⌘Q + S2 等效回归）；C12/C15 冻结判定经 owner 等价强度改写（权威文本在归档 design.md D3，§C 原文不回填）。遗留本机环境事项（非代码债务）：①仓库目录内 rustc 写 proc-macro dylib 间歇损坏（mis-aligned LINKEDIT；/tmp 与 CI 正常；冷 Release 构建可能复发，待 owner 排查安全软件/EDR）；②`~/.fvm/versions/3.47.7` 为空、fvm 包装器离线挂起（实施直用 homebrew Flutter 3.47.7，与 `.fvmrc` 一致），待修复。CI `Build_MacOS` 将以 SPM 路径首跑回归。每次勾选/归档后须同步本节计数。

**2026-11-29 21:09 状态（覆盖下方历史；探针已在远程生效，C15 已裁定改写）**：owner 授权提交并 push 21:02 批次 → commit **`0e3d5b9`** `chore(ci): 移除一次性环境探针；结清 S1/S2 实机验收并修订 #26 design`（6 文件 / 36 插入 / 26 删除），`git push origin main` 成功 `b8653be..0e3d5b9`；**本地与 `origin/main` 一致，远程 `build.yml` 已无探针 step**（已复核 `origin/main:.github/workflows/build.yml` 无 `probe_exit` 残留）。随后 owner 指令「裁定 C15 改写」：C15 由「S1 macOS ⌘Q 与 S2 Windows 顶栏仍标注待补、不得计为通过」正式改写为**「已验收，回归 SPM 后 MUST NOT 使这两项功能失效」**，落在 `restore-spm-integration/tasks.md` 3.8 与 `design.md` D3；按 design D3，该改写属事实基础变更后的等价强度判定，未删减条目、未降低标准，且经 owner 明确同意。`design.md` Risks / Open Questions 与 `BACKLOG.md` ACC 行同步；**归档 `implementation-contract.md` §C 的 C15 保留立项时原文（归档边界不回填），tasks 3.8 备注已写明权威覆盖声明**，实施阶段以活动 change 工件为准。`restore-spm-integration` tasks 仍 **2/21**，工程基线仍为 A（CocoaPods），实施与构建/GUI 验收待 owner 单独授权。归档 32、正式 specs 34、活动 change 1。**C15 改写这批改动未提交、未 push**，提交与归档须 owner 单独授权。每次勾选/归档后须同步本节计数。

**2026-11-29 21:02 状态（覆盖下方历史；ACC 债务结清、CI 探针移除、design.md 已修订）**：owner 三项指令已执行。① **S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机验证通过**（按 owner 结论采信，无截图入库），BACKLOG `ACC` 行标记已结清、ROADMAP #22/#23 实机证据状态更新；归档 `delivery.md` 保留当时「待补」记录不回填。留痕冲突：`implementation-contract.md` §C 的 C15 与 `restore-spm-integration/tasks.md` 3.8 仍冻结「标注待补、不得计为通过」，按 design D3 不得自动改写，须 owner 在实施阶段裁定是否改为「已验收，回归 SPM 后不得失效」。② **一次性 CI 探针已从 `.github/workflows/build.yml` 的 `Build_MacOS` 移除**（删 9 行，首 step 恢复 `actions/checkout@v7`）；run `46256407746` 的 `probe_exit=0` 日志仍是条件 4 的实机证据，design.md 已登记「CI 证据时效性」风险（镜像升级须重新取证）。**该移除仅在工作区，远程 `origin/main` 仍为 `b8653be`（含探针），须授权提交并 push 才生效**。③ `restore-spm-integration/design.md` 已系统修订：Context 表、Non-Goals、D1 / D3 阶段增补、Risks、Migration Plan、Open Questions；**D1–D5 规则原文未改写**，归档工件不动。`restore-spm-integration` tasks 仍 **2/21**，工程基线仍为 A（CocoaPods），实施、构建/GUI 验收仍待 owner 单独授权。归档 32、正式 specs 34、活动 change 1。本批改动**未提交、未 push**（本地 HEAD `aaef6dd` 领先 `origin/main` 1 个提交）；提交与归档须 owner 单独授权。每次勾选/归档后须同步本节计数。

**2026-11-29 20:10 状态（覆盖下方历史；#26 排期已确认，实施待授权）**：owner 授权提交 20:00 状态同步（commit `aaef6dd`，4 文件 / 9 插入 / 3 删除，提交后工作区干净；**未 push**，本地领先 `origin/main` 1 个提交）并明确确认 5.2 实施排期。`restore-spm-integration`（#26）tasks **2/21**（5.1 / 5.2 已勾选；1.x–4.x 共 19 项未勾选）。design D1 三项实施启动前置**全部满足**：D3 条件 4 成立、owner 确认排期、验收环境登记（主验收 VSCode 内置终端 `probe=0`；CI `macos-15` `probe_exit=0`；WorkBuddy 内置终端 71 为受限对照，仅记录预期失败）。**排期确认 ≠ 实施授权**：工程基线仍为 A（CocoaPods，正式 spec Requirement 3），A1–A9 改动集合、MODIFIED delta 合入、构建/GUI 验收均须 owner 单独授权并按 §G 派活；`pubspec.yaml` / `pubspec.lock` / `macos/` 零差异，未恢复 SPM 集成。归档 32、正式 specs 34、活动 change 1。S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机证据仍待补；CI 一次性探针 step 仍常驻 `build.yml`，去留待 owner 裁定。本次 5.2 勾选与三文件同步**未提交**，提交与归档须 owner 单独授权。每次勾选/归档后须同步本节计数。

**2026-11-29 20:00 状态（覆盖下方历史；D3 条件 4 已由 owner 确认成立）**：活动 change 1 个——`restore-spm-integration`（#26），tasks **1/21**（5.1 已勾选；5.2 与 1.x–4.x 共 20 项未勾选）。CI `macos-15` 实机 probe 由 architect 经 `gh` CLI 代跑：run `46256407746` 的 `Build_MacOS` 输出 **`probe_exit=0`**（`runner=macOS/ARM64 image=macos15`），run 整体 success；owner 20:00 确认「宿主沙盒不再是验收约束」并接受 `analyze.yml` 的 `apple-directory-access` 同镜像结果复用 → **D3 条件 4 成立**（条件 1/2/3 仍否）。按 design D3「满足任一条件即 SHALL 启动实施 change 的排期（须 owner 确认）」，触发窗口已打开；但正式 spec `distribution/dependency-strategy-governance` Requirement 3 规定实施 change 生效前 `enable-swift-package-manager: false` SHALL 保持，故**当前工程基线仍为 A（CocoaPods）**，`pubspec.yaml` / `pubspec.lock` / `macos/` 零差异，未恢复 SPM 集成。实施排期（5.2）仍待 owner 明确确认，不得由本次确认或 probe 成功隐式启动；正式 spec Requirement 4 与 `implementation-contract.md` §D 的受限宿主显式记录义务、C1–C15 冻结清单、§E App Sandbox 独立评估均不得因本确认删减。HEAD `b8653be` 已含一次性 CI 探针 step 且已 push；归档 32、正式 specs 34。本轮仅勾选与三文件状态同步，**未授权提交、归档与实施**。S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机证据仍待补。每次勾选/归档后须同步本节计数。

**2026-11-29 04:50 状态（覆盖下方历史；实施 change 已立项）**：owner 手动提交归档结果（HEAD `2e3b1a0`，工作区干净）并指令立项实施 change。活动 change 1 个——`restore-spm-integration`（#26，实施定义型，tasks 全未勾选、零代码改动）；归档 32、正式 `openspec/specs/` 34 份。四件套输入为 `archive/2026-11-29-restore-spm-dependency-strategy/implementation-contract.md`（§A–§G）；含对 `distribution/macos-debug-build-environment` 的 **MODIFIED delta**，替换「SHALL 关闭 SPM」与「受限宿主下 MUST 启动成功」两项要求，避免正式 specs 矛盾。**未排期**：D3 四条触发条件仍未完全满足（条件 4 的 CI `macos-15` 未实机 probe），实施启动须 owner 判定条件并确认排期，不得由单次构建失败或 probe 成功隐式触发。当前基线仍为 A（CocoaPods），`pubspec.yaml` / `pubspec.lock` / `macos/` 零差异。S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机证据仍待补。本次立项**未授权提交与归档**。每次勾选/归档后须同步本节计数。

**2026-11-29 04:41 状态（覆盖下方历史；SPM 规划 change 已归档）**：owner 指令执行 `openspec archive`，`restore-spm-dependency-strategy` 归档至 `archive/2026-11-29-restore-spm-dependency-strategy/`，delta `distribution/dependency-strategy-governance` 的 4 个 Requirement 合入正式 specs；归档 31→32、正式 `openspec/specs/` 33→34、活动 change 1→0。本轮为规划型：tasks 1.1–3.2（8 项）已完成并逐项勾选，产出 `decision-record.md`（一手来源查证、依赖盘点、环境矩阵、owner 决策）与 `implementation-contract.md`（改动集合/回滚、C1–C15 冻结验证清单、受限宿主处置、App Sandbox 独立评估）；owner 拍板路径 B（回归 SPM 为长期方向）、触发条件确认，VSCode 内置终端 probe=0（WorkBuddy 内置 71）。按 design D3，四条触发条件仍未完全满足（条件 4 仅 owner 侧成立、CI 侧待补测），**当前基线仍为 A（CocoaPods）**，工程改造由后续实施 change 承担。遗留：3.3「另立实施 change」经 owner 04:41 指令转后续立项、4.1 因「tasks 全部勾选」未达成保持未勾选，归档时 tasks 9/11，详见归档 README §3。`pubspec.lock` 零差异、`git diff --check` 通过、归档后 `validate --specs --strict` 34 passed / 0 failed。**本次授权归档，未授权提交与 push**；归档产生的目录移动、新增正式 spec 与三文件同步尚未 `git add` / `commit`。S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机证据仍待补。每次勾选/归档后须同步本节计数。

**2026-11-29 状态（覆盖下方历史；三个 change 已归档提交）**：owner 指令归档并提交 `s1-macos-cmd-q-quit`（7/7）、`s2-remove-nonmac-inline-menu`（8/8）、`macos-debug-run-sandbox-recovery`（14/14），归档目录 `openspec/changes/archive/2026-11-29-*`，三份 delta 合入正式 specs；归档 31 个、正式 `openspec/specs/` 33 份，活动 change 1 个——`restore-spm-dependency-strategy`（规划型，仅立项不改代码）。S1/S2 实现已由 `dbc92fa` 提交；macOS debug 修复随本次提交：项目级关闭 SPM、回退 `4667dce` 的 Xcode SPM 集成、`DebugProfile.entitlements` 关闭 debug App Sandbox、`pdfrx_engine-0.4.5` pub-cache 热补丁（不入库，清缓存后需重打）。`pubspec.lock` 零差异、`flutter analyze --fatal-infos --fatal-warnings` 0 项、`git diff --check` 通过。已知债务：S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机证据仍待补（按 owner 归档指令视为验收通过）；CocoaPods registry 2026-12-02 转只读且 Flutter 未来不允许关闭 SPM，须按 `restore-spm-dependency-strategy` 规划回归；`shell/quit-shortcut` 的 Purpose 已补长以消除 strict warning。每次勾选/归档后须同步本节计数。本次授权归档与提交，未授权 push。

**2026-11-27 状态（1.19.0 已发布；S1/S2 活跃）**：活动 change 2 个——`s1-macos-cmd-q-quit`（0/7，macOS ⌘Q 退出）、`s2-remove-nonmac-inline-menu`（0/8，非 macOS 移除左上角内联菜单）；归档 28 个、正式 `openspec/specs/` 30 份。1.19.0 已发布（Windows/macOS/Linux），macOS 安装运行与干净环境首启已确认；`dev-release-data-isolation`（12/12）已归档，`foundation/data-directory-isolation` 与 `distribution/release-artifact-hygiene` 已合入正式 specs。门禁（architect 独立复跑）：结构/架构/`flutter analyze --fatal-infos --fatal-warnings` 均 0、Python 182/0/10、全量 5791/0/150。已知债务：4 条既有 UI 跨 feature 边（BACKLOG）；S1/S2 需 macOS 与 Windows/Linux 实机验收。每次勾选/归档后须同步本节计数。

2026-11-21 owner指令归档并提交UX1 5A基本工作，未授权push。阶段快照：`openspec/changes/archive/2026-11-21-ux1-bookshelf-workspace-phase-4-5a-foundation/`；含5A.1审计、5A.2纠偏计划、Batch A–D已交付切片及标签布局/排序。Batch B后续项、owner GUI复核与6.x/7.x仍未完成，活动change继续保留，不整项archive或合入未实现delta。

2026-11-18 owner已验收UX1搜索/详情及全局卡片交互阶段（5.1–5.4、5.6–5.13），授权阶段归档提交，未授权push。归档 `openspec/changes/archive/2026-11-18-ux1-bookshelf-workspace-phase-3-search-details/`；独立15/0skip、相关128/0skip（重叠不相加）、analyze raw/unique50=38+12零新增、正常构建/保护校验通过。5.5真实GUI证据保持未勾，活动change继续6.x阅读器→7.x整体验收，不整项archive或合入未实现delta。

- **2026-11-17 最新状态**：owner已验收UX1的1.3＋F2（4.1–4.5），授权阶段归档提交，未授权此次推送。证据见 `openspec/changes/archive/2026-11-17-ux1-bookshelf-workspace-phase-2-f2/`；含作者栏独立手柄保留长按排序、全局主体绑定及正常入口首帧顺序修复。独立123/0skip与作者保护60/0skip分列；启动宿主32通过/2既有Windows skip，analyze50=38+12零新增。活动change仅余5.x搜索/详情、6.x阅读器、7.x整体验收，整项UX1仍未完成，不整项archive或合入未实现delta。
- **GUI显示教训**：`:1`为fixture虚拟显示，用命令级env隔离；owner正常启动须核对其实际桌面显示归属并清除遗留测试DISPLAY/XDG继承。IsViewable和虚拟显示截图不证明owner桌面可见；正常main须独立冷启动验证，不能仅以提前初始化窗口的harness或build成功替代。

- **2026-11-16 最新状态（覆盖下方历史排期）**：owner 已授权归档、提交并推送 UX1 已完成的书架壳层与 F1 多标签阶段（tasks 2.1–2.4、3.1–3.6，含 1.1/1.2/1.4）。阶段证据归档 `openspec/changes/archive/2026-11-16-ux1-bookshelf-workspace-phase-1-f1/`；活动 change `ux1-bookshelf-workspace` 保留未完成的 1.3、4.x F2、5.x 搜索/详情、6.x 阅读器及 7.x 整体验收。继续该 change 时读活动四件套和 tasks；复核已验收阶段时读归档 README。整个 UX1 尚未完成，不运行整项 OpenSpec archive 或合入尚未实现的 delta spec。

- 分支：**`main`**（github.com/Lezy233/Venera-PC；PR #2 于 2026-11-26 合并，v1.19.0 于 2026-11-27 发布）；2026-11-07 owner验收F11通过并授权归档推送，此次连同此前已验收的B5本地提交推送至当时的 `redesign-2026`。
- 已完成并归档：`design-system-foundation`（设计基座 + 验收缺陷 5.1–5.3 修复）；`settings-ia-cleanup`（2026-10-21 归档）；`save-bar-layout-fix`（2026-10-21 归档，commit 9669b5c）；`desktop-shell-polish`（2026-10-21 归档，commit ae00919）；`desktop-search-context`（2026-10-21 归档，commit 5833677）；`reader-quick-settings-panel`（2026-10-22 归档，commit 11c495e）；`save-feedback-placement-fix`（2026-10-22 归档，commit 63d45e7）；`chrome-binding-lifecycle-fix`（2026-10-22 归档，commit 0121b81，BACKLOG B1）；`keyboard-shortcuts`（2026-10-23 归档，commit b735663，BACKLOG F3，批次 A——动作注册表/多键位自定义/冲突检测/独立主分类/平台默认键）；`reader-mode-presets`（2026-10-23 归档，commit 1c8fbc3，BACKLOG F4，批次 A——阅读模式方案 CRUD + 面板方案切换）；`favorite-series`（2026-10-25 归档，批次 C F5——跨来源手动系列、收藏交互入口、多选 Escape、批量加入系列）；`search-profiles-author`（2026-11-03 owner验收通过并归档，实现commit c5429bb，批次 C F6+F7——搜索方案与收藏创作者平台名称树，替代旧B2作者聚合入口）。
- 2026-11-03 owner验收`comic-card-hit-target-fix`（B4）通过，按owner指令归档至`openspec/changes/archive/2026-11-03-comic-card-hit-target-fix/`；实现commit `6f65f7f`，独立174测试0skip、analyze50=38+12、GUI及正常构建通过。
- B3 `reader-preset-state-recovery`于2026-11-03经owner验收通过并归档，实现commit `526c311`：持续编辑共享19键及「跟随默认」保持绑定；独立285测试、B4保护174测试均0skip，analyze raw/unique50=38+12零新增，GUI/真实重启/正常构建与清理通过。证据见`openspec/changes/archive/2026-11-03-reader-preset-state-recovery/review.md`。
- F8 `search-target-memory`于2026-11-04经owner验收通过并归档，实现commit `3749a52`；独立59测试0skip，analyze raw/unique50=38+12零新增，GUI/真实重启/正常构建及清理通过，证据见`openspec/changes/archive/2026-11-04-search-target-memory/review.md`。
- F9 **阅读方案排序**于2026-11-04经owner验收通过并归档，实现commit `bc3f82a`；独立525测试0失败0skip、analyze50零新增，GUI/重启/正常构建与清理通过，见`openspec/changes/archive/2026-11-04-reader-preset-ordering/review.md`。此前仅本地提交，本次随F10推送。
- F10 **作者分栏/三态/每栏独立排序/平台名称单源搜索及悬停反馈**于2026-11-06由owner验收通过并授权归档推送，实现commit `cdce3e6`，归档`openspec/changes/archive/2026-11-06-favorite-author-manual-order/`。tasks4.x 3/3、独立204通过0失败0skip，analyze raw/unique50=38+12零新增，GUI/正常main构建/ps与X11清理及23文件SHA通过，见归档review-v2.2.md；v2.1独立排序历史809通过/2项HEAD基线失败/0skip未冒称本次全量重跑。B5 reader-double-page-letterbox-fix于2026-11-06经owner验收通过并归档至openspec/changes/archive/2026-11-06-reader-double-page-letterbox-fix/，实现commit 49ea8a9：固定缩略图栏下双面误用窗口尺寸导致二次缩小，仅移除错误childSize覆盖；tasks1.x 4/4，独立148通过0skip、import清理后17新增复验全绿，analyze raw/unique50=38+12具体集合零增减，GUI/正常main构建/清理与SHA通过，局限见归档review.md和delivery.md。B5此前仅本地提交，于2026-11-07随F11一并推送。2026-11-07 owner验收F11 favorites-sidebar-section-collapse通过，实现commit 4a886a6，归档openspec/changes/archive/2026-11-07-favorites-sidebar-section-collapse/：三组独立折叠/可靠记忆/当前摘要与键盘，tasks1.x 5/5，独立140通过0失败0skip（含26新增）、analyze raw/unique50=38+12零新增、GUI两项多选/窄窗/键盘/真实重启及正常main构建/清理通过，四源码SHA冻结。executor额度限制后architect仅补独立验收与收尾，未改实现。见归档review.md及acceptance.md；已按owner指令归档，本次授权推送。2026-11-07 owner确认UX1 A书架型方向与全部默认值，正式方案及验收清单位于openspec/changes/ux1-bookshelf-workspace，design-spec v0.2已同步；F1/F2纳入UX1分阶段实施，已分阶段交付归档，整体47/47（详见本节文首状态）。

## 5. 最小阅读清单

1. 本文件（AGENTS.md）
2. `openspec/ROADMAP.md` — 执行顺序与依赖
3. 若执行/验收某个 change：`openspec/changes/<name>/` 下 proposal、design、specs/、tasks.md 全部
4. 涉及 UI 外观判定：`design-spec.md`（设计契约）

**默认禁止全库探索。** 以上文件 + 被指名的源文件即全部上下文。

## 6. Herdr 协作约定（如运行在 herdr 中）

- 本机 herdr 0.9.5。Kimi Code 原生支持（`--kind kimi`）；**dsh-tui 不被识别**，只当普通终端。
- orchestrator 驱动执行 agent（codex，pane w4:p2）用 **agent 原语**：
  派活 `herdr agent prompt w4:p2 "<任务全文>"`（长文本先写 /tmp 文件再 `"$(cat /tmp/x.txt)"`），
  读交付 `herdr agent read w4:p2 --source recent-unwrapped --lines 200`，
  阻塞处理 `herdr agent wait w4:p2 --until blocked` + `herdr agent send-keys w4:p2 <key>`（选择题 down/up+enter，打开问题 shift+left）。
- 反馈回路（三层，按序使用）：① herdr 读屏（即时）→ ② openspec tasks.md 勾选 + 交付说明（会话内）→ ③ git commit/push（持久，全员可见）。
- 状态真相永远在仓库文件里：任何 agent 报告「完成」时，先用 git log / tasks.md 核对，再看屏幕说法。
- openspec CLI：`openspec validate --changes <name>` / `openspec validate --specs` / `openspec archive <name> --yes`（owner 验收通过后）。

## 测试环境（Linux）

`flutter_qjs` 在测试期通过 FFI 加载 `libflutter_qjs_plugin.so`，该库只由 `fvm flutter build linux` 产出。不把它放进动态库搜索路径时，所有 `js_*` 测试都会报 `Failed to load dynamic library 'libflutter_qjs_plugin.so'`——表现为 34 个互不相关的失败，极易误判为代码回归。

```bash
fvm flutter build linux --debug   # 产出 build/linux/x64/debug/bundle/lib/
tool/test.sh                      # 全量；也可 tool/test.sh test/app_shell
```

`tool/test.sh` 就是 `flutter test --no-pub` 加上 `LD_LIBRARY_PATH`，没有别的魔法。
