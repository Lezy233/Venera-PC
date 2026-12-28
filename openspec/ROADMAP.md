# Venera-PC UI/UX 改造路线图

> 分工：codex「architect」（规划，pane w4:p1）→ codex「executor」（执行/debug，pane w4:p2）→ owner（人工验收 → archive）
> 规则见 `openspec/config.yaml` 的 context 与 operations。已完成的 quick wins 见 `doc/ui-audit-2026-10-20.md`。
> 设计方向（2026-10-20 锁定，同日修订）：现代极简——浅色内容区 + 浅色壳，动态取色为唯一强调色来源；阅读器跟随主题不设例外；深色内容区主题为二期。详见 design-system-foundation。

## 执行顺序（依赖关系）

**2026-12-18 归档（覆盖上方状态）**：owner 实机验收全部通过，`vertical-tab-sidebar` 归档为 `archive/2026-12-18-vertical-tab-sidebar`（tasks 52/52，含 §9 实机、§10.6、§11.5、§12.5 复验）。`validate --specs --strict` **49 passed / 0 failed**，活动 change **0**，归档 **49**。本 change 落地：`workspaceTabBarPosition` 位置偏好（顶部默认/侧边）；竖向标签列表（最顶部新建按钮、五个固定入口永远新建、可拖动普通标签、左下角设置）；标签栏右键菜单移除；左缘 16px 热区悬停预览（指针在侧栏内不自动收起、拖拽放下完成重排后再评估）；macOS/Linux 侧边模式去顶栏并把后退/前进/开关收进侧栏顶部，macOS 红绿灯随侧栏显隐（原生 `setTrafficLightsVisible`），Windows 保留顶栏；收藏树只在收藏页内（窄窗选择器）；Linux 去 GTK CSD 与 VirtualWindowFrame `DragToResizeArea` 窗口缩放边；阅读器路由退出导航手势跟踪。全量 6003 通过 / 150 跳过 / 0 失败；analyze 0。（`openspec validate --archived` 仍有 4 个历史归档 change 带未勾任务：favorite-series、restore-spm-dependency-strategy、reader-skip-first-page-selection、toast-overlay-visibility，非本次引入。）

**2026-12-18 第三轮打回已修（待 owner 复验）**：`vertical-tab-sidebar` §12 完成（`a78cf75`/`dcbc223`）：竖向拖拽 B→A 的预览收起/重排丢失（250ms 放下动画 vs 160ms 隐藏定时竞态，改为 onReorder 后释放 + 按放下位置保持预览）；Linux（niri）窗口边缘鼠标缩放冲突（去 GtkHeaderBar/CSD 缩放边距 + 去 VirtualWindowFrame 的 DragToResizeArea；niri-stage 实测拖边 window_size 保持 [762,952]，左缘悬停命中）。全量 6003 通过 / 150 跳过 / 0 失败，analyze 0，架构/结构/发布校验与 openspec strict 通过；§9、§10.6、§11.5、§12.5 待 owner 实机复验。

**2026-12-18 第二轮打回已修（待 owner 复验）**：`vertical-tab-sidebar` §11 完成（`404de52`/`8ba97e5`）：侧栏左边缘热区 8→16；预览内点击（新建/关闭/切换标签、导航、搜索、设置）不再自动收起，只有指针移出/宽限期/Escape/失效才关闭；竖向标签列表顶部为新建标签按钮、固定入口与标签列表居中、左下角为设置按钮。全量 6000 通过 / 150 跳过 / 0 失败，analyze 0，架构/结构/发布校验与 openspec strict 通过；§9、§10.6、§11.5 待 owner 实机复验。

**2026-12-18 验收打回已修（待 owner 复验）**：`vertical-tab-sidebar` §10 四张修复卡完成（`a7fed8a`/`7e86b12`/`8b8930b`/`9b771fd`）：侧边模式 macOS/Linux 去独立顶栏并把后退/前进/开关收进侧栏顶部（Windows 保留顶栏）、macOS 原生红绿灯随侧栏显隐、拖拽标签期间悬停预览保持不收起、阅读器路由在导航手势起始即退出跟踪不再显示前进后退指示器。全量 5996 通过 / 150 跳过 / 0 失败，analyze 0，架构/结构/发布校验与 openspec strict 通过；§9 与 §10.6 待 owner 实机复验。

**2026-12-18 实施完成（待 owner 验收）**：`vertical-tab-sidebar` 八张模型卡（A–G2）+ 自检卡（H）全部完成，提交 `503e25a…da38f70` + 自检提交；tasks 36 项已勾 32 项，剩 §9 四条实机验收待 owner。要点：`workspaceTabBarPosition`（默认 top）设置项；竖向标签列表（五固定入口永远新建 + 可拖动普通标签）；侧栏预览改左边缘 8px 热区触发（开关悬停不再触发）；删除标签右键菜单（`Move left/Right`）与相关文案；竖向模式收藏树改在收藏页内（窄窗选择器）。全量 5978 通过 / 150 跳过 / 0 失败（+36），analyze 0，架构/结构/发布校验/openspec strict 全绿。

**2026-12-18 立项（覆盖上方状态）**：新建活动 change `vertical-tab-sidebar`（**仅 spec 草案，未开工**）：纵向标签栏（Zen Browser 参考，书签侧栏顶部五个固定入口「搜索/主页/收藏/发现/分类」置顶、点击永远新建对应根页面标签 + 下方可拖动竖向普通标签列表），设置「工作区 → 标签栏位置」顶部/侧边（默认顶部）；删除标签栏右键菜单 `Move left/Right`；侧栏折叠态预览改为窗口左边缘热区触发；竖向模式下收藏树只在收藏标签页内出现（侧栏不渲染）。已与 owner 敲定：固定入口是按钮不是常驻标签（否决方案 2/3）、点击永远新建、收藏树只在收藏页。开工待 owner 放行。活动 change 1，正式 specs 48。

**2026-12-15 收尾（覆盖上方）**：活动 change **清零**，`validate --specs --strict` **48 passed / 0 failed**，归档 **48**。本轮清掉四笔债：① js 测试假红（缺 `LD_LIBRARY_PATH`，非代码问题，新增 `tool/test.sh`，全量 5934 通过 0 失败）；② preset 写入绕过 `enabled`（写进去读不回，影响 18 个键）；③ 4 条 UI 跨 feature 依赖（allowlist 62→58）；④ WNACG 作者解析黑名单可由用户维护（按 owner 裁定「跳过黑名单里的组」）。`trackpad-swipe-linux-scroll` 经 owner 实测**现有实现已可前进后退**，不再需要改动，该 change 撤销立项（未产生代码）。版本文件已同步到 **1.20.0 / build 236**（`release.json`、`pubspec.yaml`、`CHANGELOG.md` 三者一致，`release_version.py --check --tag v1.20.0` 通过），合并与打 tag 由 owner 手动执行。

**2026-12-15 状态（覆盖下方历史）**：活动 change 清零，`validate --specs --strict` **45 passed / 0 failed**，归档 40 → **45**。本轮收尾四个 change：`bookshelf-hover-preview`（24/24）、`workspace-tab-management`（21/21）、`macos-tab-drag-window-conflict`（8/8）、`tab-strip-reorderable-list`（17/17，标签行改用 `ReorderableListView`，Linux 在 niri-stage 实机验证拖动换位）。macOS 拖标签变拖窗口的根因：隐藏标题栏的 `.fullSizeContentView` 让 NSThemeFrame 在条带内发起窗口拖动，最终用 `isMovable = false` + `startDragging()`（`performDrag` 不依赖 `isMovable`）解决。遗留待登记：preset 写入绕过 comic `enabled=true`（reader-settings change Out of Scope）、Windows/Linux 触控板前进手势（BACKLOG）、`js_*` 测试依赖缺失的 `libflutter_qjs_plugin.so`。

**2026-12-14 状态（覆盖下方历史）**：归档 5 个 change —— `jump-to-page-keyboard`（17/17）、`toast-overlay-visibility`（20/20）、`workspace-navigation-history`（25/25）、`reader-settings-save-under-popup`（16/16）、`viewer-double-tap-vs-single-tap`（8/8，代码先行于 `12d9268`，spec 反向补档）。正式 specs 36 → **41**，`validate --specs --strict` **41 passed / 0 failed**；归档 35 → **40**。本批交付摘要：跳页对话框 Enter/聚焦契约；toast 插入根 Overlay 并补结构级断言；前进历史栈 + Forward 按钮/菜单/Alt+Right + 触控板手势（规则按 macOS 实测 `design §9.2` 定稿，全窗口触发 + Firefox 式指示器）；阅读器设置写入不再被 `ImageWork` hold 掐断（先红后绿）；双击缩放不再连带触发单击。活动 change 剩 3：`reader-skip-first-page-selection`（20/26，剩 4.x 门禁/delivery 与 5.1/5.2 复验）、`bookshelf-hover-preview`（0/24）、`workspace-tab-management`（0/21），后两者前置已满足。

**2026-12-07 状态（覆盖下方历史；两个已验收 change 已逐个归档）**：① `aggregated-search-source-collapse`（#27）tasks **20/20**，归档 `archive/2026-12-07-aggregated-search-source-collapse`，新 capability `search/aggregate-source-collapse` 合入正式 specs。② `source-author-from-title`（#28）tasks **16/16**，归档 `archive/2026-12-07-source-author-from-title`，新 capability `comics/source-author-attribution` 合入正式 specs。终态：`validate --specs --strict` **36 passed / 0 failed**；归档 **35**、正式 specs **36**、活动 change **5**（按 `openspec/changes/` 实际剩余目录计）。门禁：analyze 0 项、`git diff --check` 干净、`pubspec.lock` 零差异、专项测试全绿 0 skip。已知契约歧义（`wnacg` 样本 `[遊戲CG][NEKOPARA After][有碼]` 首组为作品名但被解析为 `NEKOPARA After`）仅登记在 `BACKLOG.md`，未改 spec 也未改实现，待 owner 裁定规则边界。

**2026-11-29 深夜状态（覆盖下方历史；#26 已实施、验收、归档、推送）**：owner 指令「push 并归档」。`restore-spm-integration`（#26）实施完成 **21/21**：两轮实施（22:40 WorkBuddy 受限批次 + 23:20-23:45 非受限批次 Kimi Code 终端 probe=0），冻结清单 C1–C15 全部通过；C12/C15 两条冻结判定经 owner 按**等价强度**改写（权威文本在活动 design.md D3，归档不回填）；C12 随裁定入库 `Podfile.lock` 剪枝（13 个已迁移 SPM 插件移除、10 个仅 podspec 插件回退 CocoaPods），`swiftpm/` 保持未跟踪。提交：`9c071a6`（debug/profile App Sandbox 恢复 true，§E 单独提交）→ `f6ab942`（A1–A3 + Podfile.lock）→ `11b164b`（openspec 三件套）→ 归档+三文件同步批；delta `distribution/macos-debug-build-environment` 2 条 MODIFIED 已合入，`validate --specs --strict` 34 passed。已知本机环境缺陷（非 SPM 回归）：仓库目录内 rustc 写 proc-macro dylib 间歇损坏（mis-aligned LINKEDIT，/tmp 与 CI 正常，冷 Release 构建可能复发，待排查）；`~/.fvm/versions/3.47.7` 为空（fvm 损坏，实施直用 homebrew Flutter 3.47.7）。归档 33、正式 specs 34、活动 change 0。下一步：观察 CI `Build_MacOS` SPM 路径首跑；owner 排查本机 dylib 损坏与修复 fvm。

**2026-11-29 21:09 状态（覆盖下方历史；探针已在远程生效，C15 已裁定改写）**：owner 授权提交并 push 21:02 批次 → commit `0e3d5b9`（6 文件 / 36 插入 / 26 删除），`b8653be..0e3d5b9`，本地与 `origin/main` 一致，远程 `build.yml` 已无探针 step。随后 owner 裁定 C15 改写：由「仍标注待补、不得计为通过」改为**「已验收，回归 SPM 后 MUST NOT 使 S1 macOS ⌘Q 与 S2 Windows 顶栏失效」**，落在 `restore-spm-integration/tasks.md` 3.8 与 `design.md` D3（等价强度判定，未删减条目、未降低标准）；`design.md` Risks / Open Questions 与 `BACKLOG.md` ACC 行同步。归档 `implementation-contract.md` §C 保留立项时原文（不回填），tasks 3.8 已写明权威覆盖声明，实施阶段以活动 change 工件为准。`restore-spm-integration` tasks 仍 **2/21**，工程基线仍为 A（CocoaPods），实施待 owner 单独授权。归档 32、正式 specs 34、活动 change 1。C15 改写这批改动未提交、未 push；提交与归档须单独授权。

**2026-11-29 21:02 状态（覆盖下方历史；ACC 债务结清、CI 探针移除、design.md 已修订）**：owner 三项指令已执行。① S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏**实机验证通过**（按 owner 结论采信、无截图入库），BACKLOG `ACC` 已结清、#22/#23 状态更新；归档 delivery.md 不回填。C15 / tasks 3.8 仍冻结「标注待补、不得计为通过」，按 design D3 须 owner 在实施阶段裁定改写。② 一次性 CI 探针已从 `build.yml` 的 `Build_MacOS` 移除（9 行），首 step 恢复 `actions/checkout@v7`；run `46256407746` 的 `probe_exit=0` 仍是条件 4 证据，design.md 已登记 CI 镜像升级须重新取证的风险。**移除仅在工作区，须授权提交并 push 后远程才生效**。③ `restore-spm-integration/design.md` 已修订 Context / Non-Goals / D1 / D3 / Risks / Migration Plan / Open Questions，D1–D5 规则原文未改写。`restore-spm-integration` tasks 仍 **2/21**，工程基线仍为 A（CocoaPods），实施待 owner 单独授权。归档 32、正式 specs 34、活动 change 1。本批改动未提交、未 push；提交与归档须单独授权。

**2026-11-29 20:10 状态（覆盖下方历史；#26 排期已确认，实施待授权）**：owner 授权提交 20:00 状态同步（commit `aaef6dd`，4 文件，提交后工作区干净；**未 push**）并明确确认 5.2 实施排期。`restore-spm-integration`（#26）tasks **2/21**（5.1 / 5.2 已勾选，1.x–4.x 共 19 项未勾选）。design D1 三项实施启动前置全部满足：D3 条件 4 成立、owner 确认排期、验收环境登记（主验收 VSCode 内置终端 `probe=0`；CI `macos-15` `probe_exit=0`；WorkBuddy 内置 71 为受限对照）。**排期确认 ≠ 实施授权**：工程基线仍为 A（CocoaPods，正式 spec Requirement 3），A1–A9 改动集合、MODIFIED delta 合入与 C1–C15 验证须 owner 单独授权并按 §G 派活；本轮零工程改动、`pubspec.yaml` / `pubspec.lock` / `macos/` 零差异。归档 32、正式 specs 34、活动 change 1。下一步：**owner 单独授权实施**；CI 探针 step 去留待裁定。本次 5.2 勾选与三文件同步未提交，提交与归档须单独授权。

**2026-11-29 20:00 状态（覆盖下方历史；D3 条件 4 已由 owner 确认成立）**：`restore-spm-integration`（#26）tasks **1/21**（5.1 已勾选，其余 20 项含 5.2 未勾选）。CI probe 由 architect 经 `gh` CLI 代跑：run `46256407746` / `Build_MacOS` → **`probe_exit=0`**（`runner=macOS/ARM64 image=macos15`），run 整体 success；owner 确认「宿主沙盒不再是验收约束」并接受 `analyze.yml` 同镜像复用，上一条证据完备度保留项闭合 → **D3 条件 4 成立**（条件 1/2/3 仍否）。按 design D3「满足任一条件即 SHALL 启动实施 change 的排期（须 owner 确认）」，触发窗口已打开；但正式 spec Requirement 3 规定实施 change 生效前 `enable-swift-package-manager: false` SHALL 保持，**工程基线仍为 A（CocoaPods）**，本轮零工程改动、`pubspec.yaml` / `pubspec.lock` / `macos/` 零差异。归档 32、正式 specs 34、活动 change 1。下一步：**owner 明确确认实施排期（5.2）并授权实施**；受限宿主显式记录义务与 C1–C15 冻结清单不因本确认删减。本次仅勾选与三文件状态同步，未授权提交、归档与实施。

**2026-11-29 04:50 状态（覆盖下方历史；实施 change 已立项）**：owner 手动提交归档结果（HEAD `2e3b1a0`，工作区干净）并指令立项实施 change。新建活动 change `restore-spm-integration`（#26，实施定义型，tasks 全未勾选），四件套以 `archive/2026-11-29-restore-spm-dependency-strategy/implementation-contract.md` 为唯一输入；含对 `distribution/macos-debug-build-environment` 的 **MODIFIED delta**（替换「SHALL 关闭 SPM」与「受限宿主下 MUST 启动成功」两项），避免归档后正式 specs 出现矛盾约束。归档 32、正式 specs 34、活动 change 0→1。本轮零代码改动、**未排期**：D3 触发条件仍未（完全）满足，实施启动须 owner 判定条件并确认排期。下一步：CI `macos-15` 实机 probe 补齐条件 4、owner 确认排期；本次立项未授权提交与归档。

**2026-11-29 04:41 状态（覆盖下方历史；SPM 规划 change 已归档）**：`restore-spm-dependency-strategy` 按 owner 指令归档至 `archive/2026-11-29-restore-spm-dependency-strategy/`，`distribution/dependency-strategy-governance` 的 4 个 Requirement 合入正式 specs；归档 31→32、正式 specs 33→34、活动 change 1→0。规划产出：1.1–3.2（8 项）完成，`decision-record.md`（一手来源、依赖盘点、环境矩阵、owner 决策）与 `implementation-contract.md`（改动集合/回滚、C1–C15 冻结验证清单、受限宿主处置、App Sandbox 独立评估）。owner 拍板路径 B、触发条件确认；按 D3 触发条件仍未完全满足，当前基线仍为 CocoaPods。归档时 tasks 9/11（3.3 另立实施 change 转后续立项、4.1 未达成全勾选），见归档 README §3。下一步：另立实施 change、CI `macos-15` 实机 probe 与条件 4 判定、owner 确认排期；本次授权归档，**未授权提交与 push**。

**2026-11-29 状态（覆盖下方历史；三个 change 已归档）**：`s1-macos-cmd-q-quit`（7/7）、`s2-remove-nonmac-inline-menu`（8/8）、`macos-debug-run-sandbox-recovery`（14/14）已按 owner 指令归档至 `archive/2026-11-29-*`，三份 delta 合入正式 specs；归档 31 个、正式 specs 33 份。活动 change 1 个：`restore-spm-dependency-strategy`（规划型，保留 SPM 长期方向并治理依赖策略，仅立项不改代码）。下一步：按 #25 评估 CocoaPods registry 2026-12-02 只读期限与 Flutter 官方约束，确定迁回 SPM 的触发条件与验证清单；S1 的 macOS ⌘Q 与 S2 的 Windows 顶栏实机证据仍待补。

**2026-11-27 状态（1.19.0 已发布；S1/S2 已立项）**：活动 change 2 个——`s1-macos-cmd-q-quit`（0/7）、`s2-remove-nonmac-inline-menu`（0/8）；归档 28 个、正式 specs 30 份。1.19.0 已发布，macOS 安装运行与干净环境首启已确认；`dev-release-data-isolation` 已归档。下一步并行执行 S1/S2 两个小 change，验收后归档。

2026-11-21 owner指令归档并提交UX1 5A基本工作，未授权push。阶段快照：`changes/archive/2026-11-21-ux1-bookshelf-workspace-phase-4-5a-foundation/`；含审计、纠偏计划、Batch A–D已交付切片及标签布局/排序。Batch B后续项、owner GUI复核与6.x/7.x仍未完成，活动change继续保留，不整项archive或合入未实现delta。

2026-11-18 owner已验收UX1搜索/详情及全局卡片交互阶段（5.1–5.4、5.6–5.13），授权阶段归档提交，未授权push。归档 `openspec/changes/archive/2026-11-18-ux1-bookshelf-workspace-phase-3-search-details/`；独立15/0skip、相关128/0skip（重叠不相加）、analyze raw/unique50=38+12零新增、正常构建/保护校验通过。5.5真实GUI证据保持未勾，活动change继续6.x阅读器→7.x整体验收，不整项archive或合入未实现delta。

**2026-11-17 最新状态（覆盖下方历史）**：owner验收1.3＋F2（4.1–4.5）通过并授权阶段归档提交，未授权此次推送。证据见 `changes/archive/2026-11-17-ux1-bookshelf-workspace-phase-2-f2/`；书架/F1此前已归档推送。活动UX1仅余5.x搜索/详情 → 6.x阅读器 → 7.x整体验收，继续保留，不整项archive或合入未实现delta。

**2026-11-16 当前状态**：UX1 书架壳层与 F1 多标签阶段已经 owner 验收并授权归档、提交、推送；阶段证据见 `changes/archive/2026-11-16-ux1-bookshelf-workspace-phase-1-f1/`。活动 `ux1-bookshelf-workspace` 继续保留，余项按 1.3 对应阶段红灯 → 4.x F2 预览/多选拖放 → 5.x 搜索/详情一致性 → 6.x 阅读器交互 → 7.x 整体验收推进。下方旧的“生产未启动/待排期”为历史；尚未完成全部任务，不合并整个 delta spec。

功能愿望与新功能规划见 `openspec/BACKLOG.md`（愿景 + 候选清单 + 批次建议）。

2026-11-01 owner反馈的依赖/验收条件见BACKLOG「Owner反馈TODO」。当前F6/F7、B3/B4及F8–F10均已验收归档；B5于2026-11-06验收归档，2026-11-07随F11推送；F11于2026-11-07经owner验收通过并归档。UX1于2026-11-07完成方向确认和正式方案，F1/F2纳入其分阶段实施，已分阶段交付归档（见执行表 #17）；2026-11-24 的 UX1 计数与余项以文首状态为准。

2026-11-02 owner实际搜索未得到结果，已批准废止B2详情跨平台入口及原F7专用作者聚合链路。`search-profiles-author` 最终设计：F6搜索方案保留，F7改为收藏右栏单选创作者的平台名称树，可维护同源多名称并点击普通单源搜索。2026-11-03实现与自动化独立复核完成：113项测试全通过、0skip，analyze50=38+12零新增；F6/F7 GUI证据已重留并独立抽查通过，正常生产构建已恢复，owner于2026-11-03验收通过，已归档（实现commit c5429bb）。B3/B4已于2026-11-03由owner安排，四件套已建并校验，顺序执行；F8–F11尚未启动。

| # | Change | 内容 | 前置依赖 |
|---|--------|------|----------|
| 1 | **design-system-foundation** | 设计方向确认 + design-spec.md + token/断点系统 + 壳层规范 | 无（最先做；方向任务 1.1 需 owner 确认） |
| 2 | **settings-ia-cleanup** ✅已归档 | WebDAV 三合一（P0）/ 阅读设置作用域选择器（P1）/ 分类调整（P1） | 与 #1 可并行；断点迁移受 #1 影响处需对齐 |
| 3 | **desktop-shell-polish** ✅已归档 | 宽屏设置就地编辑（P2） | #1（断点）、#2（WebDAV 入口对齐） |
| 4 | **desktop-search-context** ✅已归档 | 命令中心三上下文行为统一（P1-6） | #1（命令中心可见性规则） |
| 5 | **reader-quick-settings-panel** ✅已归档 | 阅读内精简设置面板（P0-1 遗留） | #2 的作用域选择器（降级路径见 design.md D3） |
| 6 | **keyboard-shortcuts**（BACKLOG F3，批次 A）✅已归档 | 动作注册表 + 多键位自定义 + 冲突检测 + 独立主分类 + 平台默认键（2026-10-23 归档，commit b735663） | 无强依赖（注册表为 F1 多栈预留扩展，见 design D8） |
| 7 | **reader-mode-presets**（BACKLOG F4，批次 A）✅已归档 | 阅读模式方案 CRUD：命名快照/应用/管理 + 面板方案切换（2026-10-23 归档，commit 1c8fbc3） | settings-ia-cleanup 作用域选择器（已归档）；quick-settings 面板 |
| 8 | **favorite-series**（BACKLOG F5，批次 C）✅已归档 | 跨来源手动系列 + 收藏文件夹右键操作 + 顶部多选入口 + Escape 退出 + 批量加入系列（2026-10-25 归档，commit ce5be2a） | settings-ia-cleanup（已归档） |
| 9 | **search-profiles-author**（BACKLOG F6+F7，批次 C）✅已归档 | 搜索方案CRUD/来源排序及选项 + 收藏单选创作者平台名称树/手动维护/普通单源搜索（2026-11-03 owner验收，实现commit c5429bb，替代旧B2） | 既有搜索及收藏作者alias基础；F8前置已满足 |
| 10 | **reader-preset-state-recovery**（B3）✅已归档 | 持续编辑共享19键、跟随默认保持绑定并动态继承；285+174测试0skip、analyze50零新增，GUI/重启/正常构建通过 | 2026-11-03 owner验收通过，实现526c311；归档review.md含证据 |
| 11 | **comic-card-hit-target-fix**（B4）✅已归档 | 标题首行/封面命中、窄brief紧凑徽章；owner验收通过，实现6f65f7f，174测试/50基线及GUI通过 | 无B3技术依赖；2026-11-03单独归档，B3返工保留 |
| 12 | **search-target-memory**（F8）✅已归档 | 记忆聚合/单源及方案身份，失效可见回退、可靠保存；59测试0skip、analyze50零新增、GUI/重启/正常构建通过 | 2026-11-04 owner验收通过，实现3749a52；见归档review.md |
| 13 | **reader-preset-ordering**（F9）✅已归档 | 拖动和上/下移，跨入口顺序/绑定/继承不变；525测试0skip、analyze50零新增、GUI/重启/构建清理通过 | 2026-11-04 owner验收；实现bc3f82a，2026-11-06随F10推送 |
| 14 | **favorite-author-manual-order**（F10）✅已归档 | 作者分栏/三态/独立排序/单源搜索及卡片hover反馈 | 2026-11-06 owner验收并授权归档推送，实现cdce3e6；tasks4.x 3/3、独立204通过0skip/analyze50零新增，GUI/正常构建/清理与23SHA通过 |

| 15 | **reader-double-page-letterbox-fix**（B5）✅已归档 | 修正双面错误窗口尺寸覆盖，保护原图比例/完整性与既有阅读语义 | 2026-11-06 owner验收通过，实现49ea8a9；tasks1.x 4/4、独立148通过0skip/analyze50零新增，GUI/正常构建/清理/SHA通过；2026-11-07随F11推送 |

| 16 | **favorites-sidebar-section-collapse**（F11）✅已归档 | 本地/系列/网络独立折叠、状态记忆、当前条目摘要及键盘/菜单隔离 | 2026-11-07 owner验收，实现4a886a6；tasks5/5、独立140通过0skip/analyze50零新增，GUI/真实重启/正常构建/清理及四SHA通过，本次授权推送 |
| 17 | **ux1-bookshelf-workspace** ✅已归档 | 47/47：5.5、6.x、7.x 全部闭合；全量 5791/0/150、analyze 0；owner 2026-11-26 手动验收通过 | 2026-11-26 归档 `archive/2026-11-26-ux1-bookshelf-workspace`；4 个 delta 合入正式 specs |
| 18 | **ci-quality-gate-recovery**（实施中，14/15） | WebDAV 客户端入库为 path 依赖、两个额外失效 git 依赖改同 commit 镜像、恢复 components/features/app_shell 依赖边界、macOS 授权检查迁到 macos-15；并补齐架构 inventory、修复 CI 可见 analyze 问题、vendored 目录排除格式/分析检查 | 无硬前置；4.5 需 UX1 合入的绿灯 PR 证据；⚠ UX1 6.x 基于本分支，两者同一 PR 落地 |
| 19 | **desktop-only-ci-cd** ✅已归档 | 桌面专用 CI/CD：build/main/pr_build/analyze 收敛，移动商店工作流删除；4.1/4.3 经 PR #2 关闭 | 2026-11-26 归档 `archive/2026-11-26-desktop-only-ci-cd`；delta 合入正式 specs |
| 20 | **venera-pc-rebrand** ✅已归档 | Venera-PC 产品身份与发布命名（Windows/macOS/Linux 资产、README、元数据）；21/21 | 2026-11-27 归档 `archive/2026-11-27-venera-pc-rebrand`；delta 合入正式 specs |

| 21 | **dev-release-data-isolation** ✅已归档 | 12/12：调试数据隔离到 `dev/`、Release 路径不变、启动日志暴露数据路径、发布产物禁止含用户数据（macOS/Windows/AppImage/deb/rpm）、干净环境首启验收 | 2026-11-27 归档 `archive/2026-11-27-dev-release-data-isolation`；2 个新 capability 合入正式 specs；不迁移/删除既有数据 |

| 22 | **s1-macos-cmd-q-quit** ✅已归档 | macOS 增加 ⌘Q 退出快捷键：注册表 `app.quit`、菜单显示加速键、与 `windowManager.close()` 同一路径、输入/捕获保护；核对原生 `MainMenu.xib` 与 Flutter 菜单双入口（7/7） | 2026-11-29 归档 `archive/2026-11-29-s1-macos-cmd-q-quit`；`shell/quit-shortcut` 合入正式 specs；实现 `dbc92fa`；2026-11-29 21:02 owner 实机验收 ⌘Q 通过（归档 delivery.md 保留当时「待补」记录，不回填） |
| 23 | **s2-remove-nonmac-inline-menu** ✅已归档 | 非 macOS 移除左上角内联菜单（`DesktopInlineMenuBar`），逐项核对原菜单项的可达入口并清理文案/测试；macOS 菜单不变（8/8） | 2026-11-29 归档 `archive/2026-11-29-s2-remove-nonmac-inline-menu`；`shell/inline-menu-portability` 合入正式 specs；实现 `dbc92fa`；2026-11-29 21:02 owner 实机验收顶栏通过（归档 delivery.md 保留当时「待补」记录，不回填） |
| 24 | **macos-debug-run-sandbox-recovery** ✅已归档 | 受限宿主下 `fvm flutter run -d macos` 端到端恢复：项目级关闭 SPM、回退 Xcode SPM 集成、debug 关闭 App Sandbox、pub-cache 热补丁（14/14） | 2026-11-29 归档 `archive/2026-11-29-macos-debug-run-sandbox-recovery`；`distribution/macos-debug-build-environment` 合入正式 specs；`pubspec.lock` 零差异 |
| 25 | **restore-spm-dependency-strategy** ✅已归档（规划型，9/11） | 保留 SPM 长期方向，治理依赖生命周期：CocoaPods registry 只读期限、Flutter 官方约束、迁回触发条件与验证清单；不改代码、保留当前可运行修复 | 2026-11-29 04:41 归档 `archive/2026-11-29-restore-spm-dependency-strategy`；`distribution/dependency-strategy-governance` 合入正式 specs；owner 拍板路径 B、触发条件确认；3.3 另立实施 change 转后续立项、4.1 因 tasks 未全勾选保持未完成，见归档 README §3 |
| 26 | **restore-spm-integration**（已立项，实施定义型，**排期已确认，实施待授权**） | 回归 SPM 的工程改造定义：A1–A9 改动集合、§B 9 步回滚、C1–C15 冻结验证清单、受限宿主显式处置、App Sandbox 独立评估；含对 `distribution/macos-debug-build-environment` 的 MODIFIED delta | 由 #25 的 `implementation-contract.md` 直接派生；2026-11-29 04:50 立项、零代码改动，20:10 tasks **2/21**（5.1 判定条件 4 成立、5.2 确认排期并登记验收环境）。前置全部闭合：CI `macos-15` 实机 probe（run `46256407746`）`probe_exit=0` + VSCode 内置终端 `probe=0` + owner 确认「宿主沙盒不再是验收约束」并接受 `analyze.yml` 同镜像复用 → D3 条件 4 成立（1/2/3 仍否）；owner 20:10 明确确认实施排期；主验收环境登记为 VSCode 内置终端（WorkBuddy 内置 71 为受限对照）。当前工程基线仍为 A（CocoaPods，正式 spec Requirement 3）；**仍待 owner 单独授权实施**（A1–A9 + MODIFIED delta 合入 + C1–C15 + §E），排期确认不等于实施授权，不得隐式触发 |
| 27 | **aggregated-search-source-collapse** ✅已归档 | 聚合搜索页按来源折叠：标题行右侧独立折叠控件、折叠只隐藏结果区（不销毁已加载数据/不重新请求）、折叠态状态摘要、折叠集合纳入工作区现场捕获、键盘与语义可操作（20/20） | 2026-12-07 归档 `archive/2026-12-07-aggregated-search-source-collapse`；新 capability `search/aggregate-source-collapse` 合入正式 specs；owner 实机验收 2026-12-07（5.1/5.2）；实现见 commit `0f2a94d` |
| 28 | **source-author-from-title** ✅已归档 | 作者与上传者分离（删除 uploader→author 回退）、按来源注册的「标题 → 作者」规则（首个 `wnacg`，带元数据黑名单）、作者标签优先、既有错误作者仅在「旧值 == 本次 uploader 且来源未变」时由单条元数据刷新纠正；文件夹级检查不推断作者（16/16） | 2026-12-07 归档 `archive/2026-12-07-source-author-from-title`；新 capability `comics/source-author-attribution` 合入正式 specs；owner 实机验收 2026-12-07（5.1/5.2）；已知契约歧义（首组为作品名样本）登记在 `BACKLOG.md`，未改 spec/实现 |
| 29 | **desktop-ui-refresh** ✅已归档 | 桌面设置与壳层视觉重构：超椭圆圆角与全局默认、设置重排/搜索/浮动面板/控件语义、悬浮侧栏与折叠悬浮导航、返回键去重、详情页宽屏居中、快捷键单行与重置条件（8 个提交） | 2026-12-19 owner 验收通过并归档 `archive/2026-12-19-desktop-ui-refresh`；修改 7 份正式 specs（design-system/desktop-shell、design-system/tokens、settings/navigation、settings/inplace-editing、shell/shortcuts、shell/bookshelf-workspace、workspace/vertical-tabs）；analyze 0、全量 6088 通过/150 跳过/0 失败 |
| 30 | **floating-nav-overlay** ✅已归档 | 折叠侧栏悬浮胶囊改 overlay 与页面头部同行（取消 52px 占位）、页面头部/自定义左栏避让按水平重叠、阅读器顶栏共行去重返回与拖窗、头部控件统一几何与 macOS 原生红绿灯 AppKit 定位/系统悬停菜单（T6:A–N） | 2026-12-20 归档 `archive/2026-12-20-floating-nav-overlay`；修改 `design-system/desktop-shell`、`shell/bookshelf-workspace`，新增 `reader/chrome` 相关要求；全量 6119 通过/150 跳过/0 失败 |
| 31 | **favorites-workspace-refresh** ✅已归档 | 收藏页专属左/右栏开关归位（左文件夹栏宽屏常驻、点文件夹不收起）、排序按文件夹持久化修复、右栏统一显示/排序/筛选与页头单一入口（T6:D–F） | 2026-12-20 归档 `archive/2026-12-20-favorites-workspace-refresh`；修改 `favorites/sidebar-sections`，新增 `favorites/workspace-layout` |
| 32 | **favorites-author-views** ✅已归档 | 作者分栏简化（纵向作者头+常规网格、恢复外部拖卡）、「全部」文件夹作者筛选按收藏夹分组、筛选/清除与进入文件夹保留（T6:G–H） | 2026-12-20 归档 `archive/2026-12-20-favorites-author-views`；新增 `favorites/author-views`，修改 `favorites/author-manual-order`（删除旧作者横栏/三态/独立排序要求）与 `favorites/sidebar-sections` |
| 33 | **default-side-tab-bar** ✅已归档 | 默认标签栏位置改「侧边」（缺失/非法回退侧边，已有显式 `top` 保持顶部）；遮挡影响的测试夹具显式设回顶部（T6:K） | 2026-12-20 归档 `archive/2026-12-20-default-side-tab-bar`；修改 `workspace/vertical-tabs` |
| 34 | **fixed-settings-page** ✅已归档 | 设置改为工作区级固定页面（不进入标签路由栈/不改标题/历史/现场，旧记录迁移）；左下设置按钮统一与顶部固定入口一致的方形 icon 按钮（T7:A） | 2026-12-27 owner 验收通过并归档 `archive/2026-12-27-fixed-settings-page`；新增 `workspace/fixed-settings`，修改 `workspace/vertical-tabs` |
| 35 | **workspace-refresh-action** ✅已归档 | 侧栏头部与折叠胶囊新增第四键「刷新」（胶囊 168/避让 176、侧栏宽 256）；顶层路由刷新通道与加载页/阅读器刷新语义（T7:B–C） | 2026-12-27 owner 验收通过并归档 `archive/2026-12-27-workspace-refresh-action`；新增 `workspace/refresh`，修改 `design-system/desktop-shell`、`workspace/vertical-tabs` |
| 36 | **design-consistency-audit** ✅已归档 | 静态设计门禁（白名单基线）+ 状态矩阵审计与缺陷清单；修复详情 loading 居中帧、深色壳层背景、拖拽代理超椭圆与暗色 Tooltip（T7:D–E） | 2026-12-27 owner 验收通过并归档 `archive/2026-12-27-design-consistency-audit`；新增 `design-system/design-consistency`，修改 `design-system/desktop-shell` |
| 37 | **design-audit-cleanup** ✅已归档 | 清零 A-01–A-10：键位胶囊/章节指示器/滚动条/归档对话框超椭圆、elevation→AppShadows/平面、裸黑白色→主题角色（E-18/E-19 例外）、共享超椭圆拖拽代理覆盖全部 ReorderableListView（T8:A–C） | 2026-12-27 owner 验收通过并归档 `archive/2026-12-27-design-audit-cleanup`；修改 `design-system/design-consistency`；白名单收缩至 20 条/42 匹配 |
| 38 | **macos-sidebar-flat-traffic-lights** ✅已归档 | macOS 侧边标签栏红绿灯：自绘扁平可见圆点随侧栏同帧滑动、原生近零 alpha 透明命中层提供绿钮原生悬停菜单与窗口动作、原子 `setTrafficLightsState` 通道、悬停变暗+关闭/最小化/最大化图标 160ms 动画、悬停状态经 `trafficLightsHover` 回传（T9:D/E/F） | 2026-12-28 owner 验收通过并归档 `archive/2026-12-28-macos-sidebar-flat-traffic-lights`；修改 `design-system/desktop-shell`、`workspace/vertical-tabs`；design-spec v0.16 + E-20 |
当前状态：**F10于2026-11-06经owner最终验收通过并授权归档推送**，实现cdce3e6，归档2026-11-06-favorite-author-manual-order，复核证据见归档review-v2.2.md；F9此前本地提交随本次推送。**B5 reader-double-page-letterbox-fix已于2026-11-06经owner验收通过并归档提交**（实现49ea8a9，tasks4/4、148通过0skip/analyze50零新增、GUI/正常main构建/清理及SHA通过，局限见归档review.md；2026-11-07随F11推送）；F11收藏侧栏分类折叠于2026-11-07经owner验收通过并归档2026-11-07-favorites-sidebar-section-collapse，实现4a886a6，tasks5/5、独立140通过0skip/analyze50零新增，GUI/真实重启/正常构建/清理及四SHA通过，本次授权推送。2026-11-07 owner确认UX1 A书架型方向及全部默认值，正式方案位于openspec/changes/ux1-bookshelf-workspace；截至2026-11-24，F1/F2 与 5.x 已分阶段交付归档，UX1 整体 47/47（owner 已验收），详见文首状态与执行表 #17–#20。

## 已完成（quick wins，不在 changes 中）

- 设置页双栏默认着陆（settings_page.dart）
- Reading 页 7 组分组标题（reader.dart）
- 搜索框上下文提示语（desktop_top_bar.dart）

## 验收后归档

每个 change 由 owner 验收后运行 `openspec archive <name>`，delta spec 合并进 `openspec/specs/`。
归档前执行 agent 必须完成：flutter analyze 基线50项零新增、tasks.md 全部勾选、新增词条已补 zh_CN/zh_TW。

2026-11-03 owner人工验收：B4通过，未发归档推送指令；B3不通过，要求选中的方案成为持续编辑目标。planner已修订B3四件套，保留19键范围并明确同ID共享、None退出保留效果、旧引用迁移及失败恢复；交executor执行3.x/4.x后再次独立复核。B4实现与工件作为保护基线，不混入返工。

2026-11-03 owner明确「先归档推送B4，B3继续完成」：B4实现6f65f7f，归档2026-11-03-comic-card-hit-target-fix；B3保持活动change，未提交返工实现、未归档，待剩余窄回归/GUI与跟随默认语义完成后另行验收。

2026-11-03 owner裁定B3跟随默认：保持方案绑定并保存共享继承行为，按各目标上层模式策略动态求值；planner补充D2.4/spec/tasks3.5。既有窄35测试、已定GUI/真实重启及正常构建完成，待继承分支实现后最终回归及独立复核。

2026-11-03 owner最终验收B3通过并授权归档推送；实现526c311，归档2026-11-03-reader-preset-state-recovery。历史未完成记录以上述最终状态为准；接续F8 → F9。

2026-11-04 owner验收F8通过并授权归档推送后执行F9；F8实现3749a52，归档2026-11-04-search-target-memory。F9沿既定四件套交executor新会话，不启动其他change。
