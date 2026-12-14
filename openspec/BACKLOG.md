# Venera-Next 产品愿景与功能候选清单（Backlog）

> 维护者：codex「architect」（规划）。新增功能愿望随时追加到候选清单（一行粒度），排期时才走 `/opsx:propose` 写详细规格。
> 执行顺序与依赖关系见文末批次建议；changes 的执行顺序见 `openspec/ROADMAP.md`。

## 产品愿景（2026-10-20 定稿）

**一段话**：Venera-Next 是 PC 优先的漫画阅读与收藏管理工具——发现、检索、收藏、追更、阅读在一个窗口内高效完成，键盘可全程操作；浏览与管理为效率服务，阅读为沉浸服务。

- **给谁用**：owner 本人（重度多源漫画读者）；不追求大众市场
- **核心场景**：多源检索与聚合 → 收藏与追更管理 → 长时间沉浸阅读
- **设计基调**：现代极简（浅色内容区 + 浅色壳，阅读器跟随主题不设例外），见 design-system-foundation
- **非目标**：不做内容分发/社区/账号体系；不做服务端；不内置漫画源（继承上游立场）

**愿景的用法**：新功能请求出现时先问"它服务于哪个核心场景"。三个场景都不沾的，原则上不进 backlog。

## 功能候选清单

| # | 功能 | 一句话 | 价值假设 | 成本 | 框架要求 | 依赖 | 批次 |
|---|------|--------|----------|------|----------|------|------|
| F1 ✅阶段已验收 | 页面多开 | 同一窗口多标签/独立内容栈、后台打开/按需加载、返回/关闭策略及真实重启恢复 | 2026-11-16 owner授权阶段归档提交推送，见 UX1 tasks3.1–3.6 与阶段归档 | 大 | 已实现多内容栈，F2沿此宿主继续 | design-system-foundation | B · 锚点① |
| F2 ✅阶段已验收 | 临时预览与多选拖放 | Space浮层预览、Enter当前打开、Cmd/Ctrl后台、复选框与作者手柄 | 2026-11-17 owner验收，授权阶段归档提交 | 中 | 复用F1多栈；保留作者栏原长按独立排序 | F1已完成 | B · 锚点② |
| ~~F3~~ ✅已完成（2026-10-23 归档，keyboard-shortcuts，commit b735663） | 快捷键 + 自定义 | 完整快捷键体系 + 用户自定义键位（多键位/动作）+ 冲突检测 | PC 效率工具的及格线；自定义是 owner 的明确诉求 | 中 | 动作注册表（已实现，为 F1 多栈预留扩展） | 无 | A |
| ~~F4~~ ✅已完成（2026-10-23 归档，reader-mode-presets，commit 1c8fbc3） | 阅读模式方案 CRUD | 保存/命名/切换多套阅读模式组合（翻页模式+布局+手势打包） | 不同漫画类型需要整套切换而非逐项调 | 中 | 命名预设与作用域机制正交（已实现） | settings-ia-cleanup ✅（2026-10-21 归档） | A |
| ~~F5~~ ✅已完成（2026-10-25，favorite-series，批次 C） | 收藏按系列手动归类 | 收藏页把多平台同一系列漫画归入用户自定义的"系列"组 | 跨源收藏的最大痛点：同一作品散在多处 | 中 | 低（数据模型 + 收藏页 UI）；可复用现有文件夹机制或新建 series 实体 | settings-ia-cleanup（收藏设置分类可能调整） | C |
| ~~F6~~ ✅已完成（2026-11-03归档，search-profiles-author，commit c5429bb） | 自定义聚合搜索方案 | 用户定义多套聚合搜索组合（参与源/顺序/过滤条件），一键切换 | 不同检索目的（找新漫/追作者/补全）需要不同源组合 | 中 | 低-中（聚合搜索已有 `aggregated_search_page` 基础） | 无强依赖 | C |
| ~~F7~~ ✅已完成（2026-11-03归档，search-profiles-author，commit c5429bb） | 创作者的平台名称 | 收藏右栏单选创作者后显示来源名称树，维护同源多名称，点击执行对应来源普通搜索（2026-11-02 owner批准替换原设计） | 追作者时准确使用其在不同平台的名称，不依赖专用作者查询接口 | 中 | 现有作者alias/收藏侧栏与单源搜索 | 与F6同属已归档search-profiles-author | C |
| ~~B1~~ ✅已完成（2026-10-22，chrome-binding-lifecycle-fix，commit 0121b81） | 修复 chrome 构建期绑定缺陷 | `main_page.dart:74` didChangeDependencies 同步绑定动作 → `desktop_chrome.dart:109` 触发 setState-during-build；移至帧后回调并稳定回调引用（3995a9f 引入，save-bar-layout-fix 诊断附带发现） | 启动即报红的框架错误，可能掩盖其他构建期问题 | 小 | 低（纯生命周期时序修复） | 无 | A |
| S1 ✅已归档（2026-11-29） | macOS ⌘Q 退出应用 | macOS 平台补上 ⌘Q 退出快捷键：菜单“Quit Venera-PC”显示并响应 ⌘Q；系统菜单 `Quit APP_NAME`（keyEquivalent=q）当前指向 Flutter 外部，需由 Dart 侧统一接管或校验；其他平台行为不变 | macOS 用户的系统级肌肉记忆，缺失会让应用“无法用键盘退出” | 小 | 复用现有快捷键动作注册表与 `DesktopApplicationMenuBar` 原生加速器机制；注意输入框/快捷键捕获时不得误触发 | 无 | E |
| S2 ✅已归档（2026-11-29） | 非 macOS 移除左上角内联菜单 | Windows/Linux 构建隐藏左上角的「文件」「视图」「导航」内联菜单（`DesktopInlineMenuBar`，当前仅非 macOS 渲染）；保留 macOS 原生应用菜单；同一功能需保证可从设置页或窗口控制（如侧栏开关、全屏）访问，必要时先做“无菜单可达性”核对 | owner 反馈左上角一排菜单按钮与 A 书架壳层风格冲突，占用顶栏空间 | 小-中 | 菜单项迁移/移除后要更新 `keyboard_shortcuts_test` 中依赖 `DesktopApplicationMenuBar.menus` 的断言；不得删掉唯一的“关闭窗口/全屏/导航”入口 | 无 | E |

## Owner 反馈 TODO（2026-11-01）

本清单记录排期与验收边界，不代表已实现或已批准开启全部change。F6/F7、B3/B4、F8/F9均已验收归档；F10于2026-11-06经owner验收通过并归档，实现cdce3e6，tasks4.x 3/3、独立204通过0skip、analyze50零新增、GUI/正常构建/清理通过，本次授权推送。UX1 已于 2026-11-26 由 owner 手动验收并归档（47/47）。F11于2026-11-07经owner验收通过并归档2026-11-07-favorites-sidebar-section-collapse，实现4a886a6，本次随此前B5本地提交一并推送。

| ID | 优先级 | TODO | 归属与依赖 | 验收条件 |
|----|--------|------|------------|----------|
| ~~B2~~ ✅已由F7替代并验收归档 | P1 | 原作者详情跨平台入口已废止，改新F7平台名称树 | 2026-11-02 owner批准替换，见归档search-profiles-author四件套 | 原按钮/作者专用链路移除；收藏右栏单选时出现平台多名称树，可手动维护、点击普通单源搜索；原单源标签行为保留 |
| B3 | P1 | 阅读模式方案应用与选择状态恢复 | owner验收通过并归档2026-11-03-reader-preset-state-recovery，实现526c311；285+174测试0skip、analyze50零新增、GUI/重启/正常构建通过 | 选中方案后修改19键直接保存到同一方案、选择不清空；跟随默认保存动态继承行为并保持绑定；重进/重启一致；共享/隔离及失败恢复正确 |
| B4 | P1 | 漫画卡片标题点击区域修正 | owner已验收并归档：2026-11-03-comic-card-hit-target-fix，实现6f65f7f；174测试/50基线及GUI通过 | 标题第一行、后续行及封面均能按当前视图规则打开详情；长标题、不同卡片布局均覆盖；多选时点击遵循选择语义；右键、独立按钮不误触详情 |
| B5 | P2 | 双面翻页时漫画上下出现黑边，单面翻页正常 | 2026-11-06 owner验收通过并归档2026-11-06-reader-double-page-letterbox-fix，实现49ea8a9；tasks4/4、独立148通过0skip、analyze50零新增、GUI/正常构建/清理/SHA通过；2026-11-07随F11推送 | 查明并修复双面翻页额外上下黑边；保留图片比例与完整内容，不以裁切或拉伸掩盖问题；单面翻页显示不回退 |
| F8 | P2 | 搜索目标选择持久化 | owner验收通过并归档2026-11-04-search-target-memory，实现3749a52；独立59测试0skip、analyze50零新增、GUI/重启/构建通过 | 选择「聚合搜索」后，关闭搜索界面、重新搜索及重启应用均保留；切换单源同样记忆；被记忆来源失效时安全回退并明确显示；区分上次搜索目标与默认搜索方案，不相互覆盖 |
| F9 | P2 | 阅读模式方案手动排序 | owner验收通过并归档2026-11-04-reader-preset-ordering，实现bc3f82a；525测试0skip/analyze50/GUI通过，2026-11-06随F10推送 | 管理页可拖动排序，并提供上移/下移等非拖动操作；重进与重启后顺序保留；设置下拉与阅读器面板使用相同顺序；移动不改变方案身份、内容或应用状态 |
| F10 | P2 | 文件夹作者分栏、三态折叠、栏内独立排序与平台名称搜索 | 2026-11-06 owner验收通过并归档2026-11-06-favorite-author-manual-order，实现cdce3e6；独立204通过0失败0skip、analyze50零新增、GUI/正常构建/清理/23SHA通过，tasks4.x 3/3，本次授权推送 | 每栏独立顺序/三态及绑定源搜索保持；卡片主区域悬停背景变化、移出恢复，邻卡/跨栏实例隔离，浅深及两布局可用，不回退点击/拖动 |
| F11 | P2 | 收藏侧栏大分类折叠 | 2026-11-07 owner验收通过并归档2026-11-07-favorites-sidebar-section-collapse，实现4a886a6；tasks5/5、独立140通过0skip、analyze50零新增，GUI/真实重启/正常构建/清理及四SHA通过，本次授权推送 | 「本地」「系列」「网络」各自可展开/折叠，沿用创作者/标签的交互；标题行和键盘均可操作；记住各组折叠状态；折叠不清除当前内容或多选状态；当前项所在分组有明确选中提示 |
| UX1 | ✅已归档（2026-11-26） | A书架型工作区与一致交互（47/47，owner 手动验收） | 归档 `archive/2026-11-26-ux1-bookshelf-workspace`；6.x、7.6 全量测试归零，5791/0/150 | 验收证据见归档 tasks/delivery/review；4 个 delta 已合入正式 specs |
| S1 | P1 | macOS 加入 ⌘Q 退出应用快捷键（已立 change `s1-macos-cmd-q-quit`） | 2026-11-27 owner 反馈；归类为平台快捷键补齐，与 F3 快捷键体系同源，不新增平行机制 | macOS 下 ⌘Q 能直接退出；菜单“Quit Venera-PC”显示 ⌘Q；输入/快捷键捕获中不误触发；Windows/Linux 无变化 |
| S2 | P1 | 除 macOS 外，构建产物去掉左上角「文件」「视图」「导航」按钮（已立 change `s2-remove-nonmac-inline-menu`） | 2026-11-27 owner 反馈；与 UX1 D3 合并顶栏一致，macOS 保留系统菜单 | Windows/Linux 顶栏不再出现内联菜单；关闭窗口/全屏/导航仍有可达入口（设置页或窗口控件）；现有快捷键与 `keyboard_shortcuts_test` 断言更新后仍全绿 |
| SPM | P1 | 回归 Swift Package Manager 并治理依赖生命周期（规划 change `restore-spm-dependency-strategy` ✅已归档；实施 change `restore-spm-integration` 已立项 #26，**5.1 / 5.2 已勾选、排期已确认，实施待授权**） | 2026-11-29 由 `macos-debug-run-sandbox-recovery` 的取舍引出；核对结论：CocoaPods registry 2026-12-02 只读仅停止接收新 Podspec、已发布版本仍可解析且构建不失效，Flutter 官方未给移除关闭开关的具体版本。owner 拍板路径 B（SPM 为长期方向）、触发条件确认；决策记录与实施契约见 `archive/2026-11-29-restore-spm-dependency-strategy/`，delta `distribution/dependency-strategy-governance` 已合入正式 specs。实施 change 含对 `distribution/macos-debug-build-environment` 的 MODIFIED delta，tasks **2/21**（5.1 判定条件 4 成立、5.2 确认排期并登记验收环境；20:10 owner 确认排期）。**D3 条件 4 已成立**：CI `macos-15` 实机 probe（run `46256407746`，`Build_MacOS`）`probe_exit=0`、VSCode 内置终端 `probe=0`，owner 20:00 确认「宿主沙盒不再是验收约束」并接受 `analyze.yml` 同镜像复用；条件 1/2/3 仍否。当前工程基线仍为 A（CocoaPods，正式 spec Requirement 3） | 明确迁回 SPM 的触发条件、插件依赖解析路径与验证清单；Release 沙盒/发布产物校验不回退；`pubspec.lock` 不变；受限宿主下的 debug 启动失败按已知环境限制显式记录（正式 spec Requirement 4，不因条件 4 成立而删减）。待办：**owner 单独授权实施**（排期 5.2 已于 20:10 确认），随后按 A1–A9 改动集合、MODIFIED delta 合入、C1–C15 冻结清单与 §E App Sandbox 独立评估执行；每次验证登记终端类型 + probe 退出码；提交与归档须单独授权 |
| ACC | ✅已结清（2026-11-29 深夜 SPM 回归后复核通过并归档） | S1/S2 实机验收证据补齐 | 2026-11-29 按 owner 归档指令视为验收通过、但两份归档 delivery.md 保留当时「待补」记录（归档工件不回填）；owner 21:02 明确实机验证通过，按结论采信、无截图入库（AGENTS.md §3 图片提交规则） | macOS 实机按下 ⌘Q 一次退出且菜单显示加速键；Windows 实机顶栏无内联菜单、F11 全屏可达 → **两项均通过**。SPM 回归后复核已通过（restore-spm-integration 实施阶段：owner 23:15 在 SPM 构建产物上实机按 ⌘Q 干净退出，Windows 顶栏按改动零重叠等效回归），C15 关闭；change 已归档 `archive/2026-11-29-restore-spm-integration/` |
| WNACG-AUTHOR | P2 | `wnacg` 标题作者解析对「首组是作品名」的样本误判 | 待办（2026-12-07 登记，owner 尚未裁定）：样本 `[遊戲CG][NEKOPARA After][有碼]`。冲突点：现规则按「标题开头首个非黑名单括号组」取作者，会解析出 `NEKOPARA After`；但该样本首组 `遊戲CG` 是体裁/分类，第二组才是作品名，作者实际不在标题里。改规则会动正式 spec `comics/source-author-attribution`（「注册来源的标题作者提取规则」与 Scenario「标题前缀给出作者」），须 owner 先裁定边界后另立 change；本次归档不私改 spec、也不改实现去覆盖 | 验收条件：明确「首组为作品名/体裁」类样本的期望输出（留空或其它）并补入表驱动样本；既有作者样本行为不回归 |

2026-12-07 归档记录：`aggregated-search-source-collapse`（聚合搜索页按来源折叠，tasks 20/20，2026-12-07 owner 实机验收通过，新 capability `search/aggregate-source-collapse` 合入正式 specs）；`source-author-from-title`（作者与上传者分离 + 按来源注册的标题作者规则，tasks 16/16，2026-12-07 owner 实机验收通过，新 capability `comics/source-author-attribution` 合入正式 specs）；归档后活动 change 5、归档 35、正式 specs 36。

B2 历史及替换状态（2026-11-02）：旧入口虽通过76项受控测试与50项analyze，owner实际搜索无结果。owner已批准移除旧作者聚合链路，以新F7「创作者的平台名称」替换；新F7与保留的F6已实现；2026-11-03 architect重新独立复跑113项测试全通过、0skip，analyze保持50=38+12且受保护文件零diff。旧/tmp证据清理后已重新留存并独立抽查F6/F7生产控件GUI（含方案编辑/切换、平台名称维护/分页/返回及窄屏）；正常生产构建已恢复。2026-11-03 owner验收通过，已提交实现c5429bb并归档至 `openspec/changes/archive/2026-11-03-search-profiles-author/`；受控来源验证不等同真实平台内容命中。

### 拓扑与建议执行顺序

1. **搜索基础已完成**：F6搜索方案与新F7平台名称树已验收归档（替代B2旧入口），F8的前置依赖已满足。
2. **修复批：B3/B4已验收归档**，保留其测试与契约作为后续保护基线。
3. **F8–F10均已验收归档**。2026-11-06 owner验收F10通过并授权推送，F9此前本地提交一并推送；F11 于 2026-11-07 验收归档；UX1 于 2026-11-26 验收归档。
4. **B5已由owner验收并归档提交**：reader-double-page-letterbox-fix仅修正双面错误尺寸覆盖，保护原图完整比例，实现49ea8a9；详见归档review/delivery及acceptance中的证据与GUI局限，2026-11-07随F11推送。F11 已于 2026-11-07 验收归档；UX1 已于 2026-11-26 验收归档。

依赖边：`search-profiles-author（F6+F7，替代B2）已验收 → F8`；`B3 → F9`。B4、F11、F10 无上述技术强依赖，列表顺序为排期建议。F1/F2 保留原候选身份，在UX1中依次作为多内容栈和临时预览实施阶段，不另建平行交互契约。

### 实施前需明确的边界

- B3：第一轮「引用+值匹配，手改失配即无」已被owner否决。返工验收以真实控件「选条漫→改瀑布流仍条漫→切回/重启保持」为主，必须同时核对方案库、绑定与实际阅读；同ID共享更新、None退出及可靠保存见修订design。
- F8：本次最低范围是上次搜索目标（聚合/单源）及所选方案身份；逐来源临时过滤条件的记忆另行界定，不能把标题“搜索选项”扩展为保存所有临时状态。
- F10：2026-11-06 owner已明确每作者栏顺序独立，D4使用文件夹+作者顺序，取代“写回唯一folder order子序列”。共享漫画仍在每栏各自排序；旧版单作者归组、每文件夹单份rank与作者名升序不恢复；不自动扩展到全部/系列视图。

### F10 替换需求（2026-11-06已验收归档）

以下需求及后续悬停补修已由owner最终验收；栏内排序按2026-11-06澄清为各栏独立。四件套、tasks、各阶段历史及最终复核见openspec/changes/archive/2026-11-06-favorite-author-manual-order/，实现cdce3e6。

- [x] **作者分栏**：文件夹内容按作者分栏，每个作者一栏，横条上下堆叠，形态类似Spotify / Apple Music首页shelf；页面整体垂直滚动。一本漫画有多个作者时可同时出现在多个栏。无作者漫画归入「未命名作者」栏并排在最后。栏顺序默认按该作者在文件夹排序中首次出现的位置；不支持栏与栏之间的拖拽排序。
- [x] **三态与持久化**：按「文件夹 + 作者」持久化每栏折叠状态，坏数据回退到正常态。
  - 折叠态：栏高固定为一行封面高度，所有栏等高；栏内漫画单行横向排列，放不下的留在栏内右侧。支持Shift+滚轮在该栏内横向浏览：Flutter桌面端自行用Listener监听PointerScrollEvent，检测Shift按下，将滚动增量转为该栏横向ScrollController的位移。栏头显示作者名和漫画本数。
  - 正常态：展开为密布排列的网格，每行本数使用现有封面列数设置；栏高为ceil(本数 / 每行本数)行并随内容变化，例如5本、每行2本为3行高。折叠与正常切换时使用AnimatedSize或等价高度过渡动画。
  - 展开态：在正常态布局底部追加平台名称面板，按source key分组，同一来源可显示多个名称；数据来自CreatorPlatformNamesStore，无数据显示空状态。展示面板不发起任何网络请求。
- [x] **态切换与命中**：栏头右侧箭头按钮在折叠态与正常态间切换；点击作者名在正常态与展开态间互切。上述手势的命中区域与长按拖拽互不冲突。
- [x] **栏内长按拖拽与独立排序**：折叠态、正常态均支持鼠标长按拖拽，只调整该栏即该作者范围内的漫画相对顺序，不允许拖到别的栏。按文件夹+作者分别持久化，每栏初始沿文件夹既有顺序；甲栏操作不影响乙栏，即使同两本漫画同时属于甲乙。普通folder order、作者栏上下顺序及其他文件夹不因栏内拖动改变；重启保持各栏不同顺序。此澄清取代原“写回folder order子序列”。
- [x] **平台名称搜索**：展开态点击某个平台名称时，打开SearchResultPage(text: 名称, sourceKey: 绑定来源)，等价于在该绑定来源以该名称作一次普通搜索；搜索选项使用该来源SearchPageData当前默认选项，与creator_platform_names_view.dart的_search()行为完全一致。不得走作者转换、聚合搜索方案或请求其他来源。已卸载或不支持普通搜索的来源保留记录，显示「来源不可用」并禁用点击。

### UX1 整体样式与交互美化 TODO（owner 2026-11-06，方案更新于 2026-11-07）

owner最初反馈“样式有点过于僵硬”“整体软件的UI/UX风格不太满意”。经过A/B/C方向探索与逐项选择，owner已确认A书架型、多标签替代分屏及全部默认值；正式方案与验收清单见openspec/changes/ux1-bookshelf-workspace。

- [x] 盘点壳层/导航、收藏与系列、搜索、详情、设置及阅读器chrome的视觉与操作问题，形成具体问题清单和优先级。
- [x] 提供少量有区别的风格方向、参考与关键页面样例（含收藏作者分栏），由owner确认目标风格后再规划实施；不将现有方向直接包装为已确认方案。
- [x] 明确全局布局层级、密度与留白、字体排版、配色、圆角/分隔、图标、动效，以及hover/pressed/selected/focus/disabled和加载/空态/失败反馈的一致规范。
- [x] 评估桌面常用流程、菜单与键盘操作、页面切换和反馈，改善整体操作感；按确认后的方向分阶段落地并由owner验收。（由 UX1 最终 47/47 验收覆盖）
- [x] 同时检查浅深主题、缩放与窄宽窗口、减少动画偏好；保留阅读器chrome跟随主题、收藏身份/独立顺序、阅读方案绑定等既有业务行为。（由 UX1 最终 47/47 验收覆盖）

2026-11-07已完成方向确认、正式proposal/design/delta spec/tasks与owner验收清单，design-spec v0.2已容纳A书架、多标签、普通阅读标签及浅深内容区。生产实现已完成并由 owner 于 2026-11-26 验收归档（47/47）；F1/F2 作为 UX1 实施阶段，未另建平行交互规则。

## 批次建议

- **批次 A（框架定稿后立即）**：F3 快捷键体系、F4 阅读模式方案。两者都挂在已有 changes 的延长线上，是"低成本高感知"的组合，也让执行 agent 先练熟 openspec 流程。
- **批次 B（框架验证锚点）**：F1 页面多开、F2 类 mac 预览。F1 的 propose 第一件事：验证 design-spec.md 的壳层规则能否容纳多内容栈（锚点验收）；F2 跟随 F1 定型后的导航形态。
- **批次 C（功能纵深）**：F5 收藏系列归类 ✅；F6搜索方案 + F7创作者平台名称 ✅（2026-11-03 search-profiles-author归档）；批次C完成。

## 已知债务（architect 维护，2026-11-25 起）

- [x] **首个 Venera-PC Release**：v1.19.0 已于 2026-11-27 发布（Windows/macOS/Linux，未签名；资产含 zip、安装包、DMG、AppImage、deb、rpm、Arch 包）。首启出现调试数据的问题由 `dev-release-data-isolation` 处理（调试数据隔离 + 产物洁净性检查）；**下次发布前仍须按该 change 的 5.1 做干净环境首启验收**（见下一条）。
- [x] **发布前干净环境首启验收**（`dev-release-data-isolation` 5.1）：2026-11-27 owner 在 macOS 干净环境首启 1.19.0 Release 验收通过——无标签、漫画源、历史与同步配置，启动日志的数据路径位于该干净目录（见归档 `archive/2026-11-27-dev-release-data-isolation/delivery.md` §9）。**每次发版前仍按同一清单重复一次**（全新用户或隔离 `~/Library/Containers/com.github.lezy233.veneranext`）；已有调试数据的机器按 `doc/development/build.zh.md` 备份并手动清理一次。
- [ ] **缩减架构 allowlist 的 4 条既有 UI 跨 feature 边**：`favorites→search`、`reader→settings`、`search→favorites`、`settings→search`。来源 `ci-quality-gate-recovery` 2.5（inventory 补齐后暴露，HEAD 已存在，仅 UI 层，无 business 反向边）；本次按基线机制登记，属已知债务。后续应以公共入口或注入重构，逐步把 `allowed_feature_edges` 从 62 缩回，不得把登记机制用于吸收新反向依赖。
- [x] **全量测试 64 项 CI 必挂失败**：`ux1-bookshelf-workspace` 7.6 已清零（2026-11-26 architect 独立复跑 5791/0/150），清单见该 change 的 `full-suite-baseline.md`，复核见 `review-6x-7.6.md`。

## 锚点机制（怎么用）

锚点功能不做实现，只做框架验收：其 propose 产出的 design.md 必须包含一节"框架容纳检查"——逐条核对 design-spec.md 的 token/断点/surface/壳层规则是否需要为本次功能新增例外。需要新增例外的，先改 design-system-foundation 的 spec 再实现。这样"为未来扩展做准备"是可执行、可验收的。

## 变更记录

- 2026-12-15：撤销 `trackpad-swipe-linux-scroll` 立项——owner 实测现有手势实现已可在 Linux 上触发前进/后退，无需改动；该 change 未产生任何代码。作者解析黑名单改由 `author-blacklist-user-managed` 交付（用户可维护），`WNACG-AUTHOR` 条目随之关闭。

- 2026-11-27：S1、S2 分别立为 `s1-macos-cmd-q-quit`（⌘Q 退出，含原生菜单双入口核对）与 `s2-remove-nonmac-inline-menu`（非 macOS 移除内联菜单并核对可达入口），均为独立小 change，0 任务待执行。

- 2026-11-27：归档 `dev-release-data-isolation`（12/12）。新增 owner 反馈 S1（macOS ⌘Q 退出）、S2（非 macOS 移除左上角内联菜单）到候选清单与 Owner 反馈 TODO，排入批次 E（小改动，可与下一轮或合并成一个 UI 细节 change）。

- 2026-11-27：归档 `dev-release-data-isolation`（12/12）——调试数据隔离到 `dev/`、Release 路径不变、路径日志、产物洁净性检查补齐真实数据名单并覆盖 deb/rpm 载荷、owner macOS 干净环境首启验收通过；`foundation/data-directory-isolation` 与 `distribution/release-artifact-hygiene` 合入正式 specs（30 份），归档 28 个。

- 2026-11-27：v1.19.0 发布（Windows/macOS/Linux；未签名）。owner 反馈 macOS 首启出现调试标签/漫画源；核对 DMG 不含用户数据，根因是 debug/release 共用 bundle id 与数据目录。新建 `dev-release-data-isolation`（0/12）：调试数据隔离、路径日志、产物洁净性检查、干净首启验收。

- 2026-11-27：文档收尾——更新 analyze 基线为 0、关闭 BACKLOG 中已被 UX1 验收覆盖的两项、把 UX1 历史阶段状态移出候选表、补充首个 Release 准备项、修正归档验收清单状态与 series spec Purpose。

- 2026-11-27：归档 `venera-pc-rebrand`（21/21）——Linux 窗口标题 `Venera-PC-Dev` owner 目视确认，CI 构建 Windows 安装/启动与 macOS DMG 全绿；全部 change 归档（27 个），正式 specs 28 份。

- 2026-11-27：rebrand 7.3 CI 证据齐备（构建 run 45675463749：Windows 安装/启动、macOS DMG 成功；代码分析全绿）；Linux 窗口标题旧名已修复并加契约测试；待 owner 确认静态替代目视后归档。

- 2026-11-26：合并 PR #2（`f07f92a`）并归档 `ux1-bookshelf-workspace`（47/47）、`ci-quality-gate-recovery`（16/16）、`desktop-only-ci-cd`（12/12）；26 个归档、27 份正式 specs；剩 rebrand 7.3。

- 2026-11-26：PR #2（head `6775807`）7 项检查全绿（5791/0/150）；ci 4.5 与 desktop-only 4.1/4.3 关闭；待 owner 合并后归档 UX1/ci/desktop-only 并同步正式 specs。

- 2026-11-26：PR #2 第二次 run 5790/1/150，唯一失败为既有 `display_image_provider_test` 的 CI 时序 flake（frames 0/2，本机 6/6）；改为有界 `_frameUntil`（断言不变，本机 15/15），待第三次 run 验证。

- 2026-11-26：PR #2 首跑 5 红定位并修复：`compact_progress_layout_test` 格式、CI 干净缓存 pdfrx_engine 0.4.5 编译补丁（新增 3.3 与 5 项测试）、macOS arm64 容量取消待重试；待新 run 验证 4.5。

- 2026-11-26：owner 手动验收通过 UX1 全部剩余项（47/47）；待授权 push 与单一 PR（含 ci 提交），合并后归档 UX1/ci 并同步正式 specs。

- 2026-11-26：UX1 6.1–6.7 与 7.6 实施交付，architect 独立复核通过（5791/0/150、analyze 0、结构/架构 0）；UX1 41/47，待 owner 7.x 验收后进入含 ci 提交的单一 PR。

- 2026-11-25：owner 采纳方案 A 调整排期——`ux1-bookshelf-workspace` 新增 7.6（64 项全量测试归零），顺序改为 UX1 6.x + 7.6 → `ci-quality-gate-recovery` 4.5 PR → desktop-only 4.3 → rebrand 7.3；ci 分支本地 14/15 未推送，4.5 待 UX1 绿灯 PR；4 条既有 UI 跨 feature 边登记为已知债务并在此记录清理项。

- 2026-11-07：owner验收F11通过并授权归档推送；实现4a886a6，归档2026-11-07-favorites-sidebar-section-collapse，5条需求合入正式spec；此前已验收的B5本地提交一并推送。剩余F1→F2及UX1，未启动其他change。

- 2026-11-06：F11实现与独立复核完成，tasks5/5、140通过0失败0skip、analyze raw/unique50=38+12零新增，GUI两项多选/窄窗/真实重启、正常main构建/清理与四SHA通过，见活动change review.md。executor额度限制后architect仅补独立验收收尾。待owner验收，未提交/归档/push。

- 2026-11-06：owner安排F11，建立favorites-sidebar-section-collapse四件套；本地/系列/网络独立折叠及可靠记忆、当前身份摘要、键盘与菜单隔离；交executor新会话，不启动F1/F2/UX1。

- 2026-11-06：owner验收B5通过并授权归档提交，实现49ea8a9，归档2026-11-06-reader-double-page-letterbox-fix，2条正式spec；本次未push。以下阶段记录保留为历史，以此最终状态为准。

- 2026-11-06：B5受控生产配置真实复现并最小修复，tasks4/4，独立148通过0skip、analyze50零新增、GUI/正常构建/清理/SHA通过；待owner验收，未提交/归档/push。受控配置不冒称owner原始输入，GUI整页键盘和缩放未验证的局限见review。

- 2026-11-06：owner安排B5双面翻页上下黑边修复，建立reader-double-page-letterbox-fix四件套/tasks1.x；保护原图完整比例、单面与其他阅读模式/方案绑定及主题，不启动其他change。

- 2026-11-06：owner最终验收F10通过并授权归档推送；实现cdce3e6，归档2026-11-06-favorite-author-manual-order，正式spec合入6条需求。F9此前本地提交随本次推送；剩余B5、F11、F1→F2及UX1均未启动。

- 2026-11-06：owner要求作者分栏卡片补悬停背景提示，追加F10 v2.2/tasks4.x；整体风格“僵硬、不满意”的反馈明确登记UX1样式/交互美化TODO，先确认风格及关键页面样例，暂未启动全局实现。

- 2026-11-06：F10 v2.1作者栏独立排序完成，tasks3.x 5/5；独立809通过/2既有失败/0skip、analyze50具体集合零新增，GUI/新PID/正常构建/精确清理与21源码SHA通过。待owner人工验收，保持未提交/归档/push。

- 2026-11-06：owner澄清各作者栏内顺序相互独立，D4不采用拒绝或联动，改为文件夹+作者分别持久化；v2.1四件套/tasks3.x继续执行，旧v2阶段工件保留，不提交/归档/push。

- 2026-11-06：F10 v2阶段交付并独立复跑800通过/2既有失败/0skip、analyze50零新增；GUI、新PID持久化、正常main构建与清理通过。tasks6/8，D4冲突取舍待owner，2.6/2.7未完成；未批准提交/验收/归档/push。

- 2026-11-05：owner将F10替换为作者shelf分栏、多作者跨栏、三态折叠、folder order子序列长按排序及平台名称单源普通搜索；完整要求已加入TODO，待重新规划，旧实现未验收且保留，未提交/归档/push。

- 2026-10-20：初版。愿景定稿；F1–F7 来自 owner；批次与锚点由 Kimi 规划。

- 2026-11-03：owner验收F6+F7并归档search-profiles-author（实现c5429bb），B2由新F7替代；剩余B3/B4/F8–F11、F1/F2及统一美化待排期。

- 2026-11-03：owner安排B3/B4，分别建立reader-preset-state-recovery与comic-card-hit-target-fix，按顺序执行和独立复核；未开启其他候选。

- 2026-11-03：B3实现提交91789e6，独立108测试0skip、analyze50零新增、三层重进/进程重启/失配及主题GUI通过，待owner人工验收；下一执行B4，未归档推送。

- 2026-11-03：B4完成独立复核，174测试0skip、analyze50=38+12零新增、GUI与正常构建通过；窄brief仅授权复用18px徽章，位置保持。实现未提交，B3/B4均待owner验收，未归档推送。

- 2026-11-03：owner人工验收B4通过；B3不通过，要求选中方案后直接持续编辑所选方案。planner修订B3四件套，交executor执行3.x/4.x；B4已验收脏改保留并保护。未获B4实现提交/归档/push指令。

- 2026-11-03：owner明确先归档推送B4、B3继续完成；B4实现6f65f7f并归档2026-11-03-comic-card-hit-target-fix。B3返工继续，阶段265测试通过、planner复验analyze50；最后补丁窄回归、GUI/正常构建及跟随默认语义尚待完成，不随B4归档。

- 2026-11-03：新增B5，记录owner反馈「双面翻页」漫画上下有部分黑边、「单面翻页」正常；仅加入TODO，未启动change或实现。

- 2026-11-03：owner裁定B3选方案后「跟随默认」保持绑定并保存继承行为；planner补充D2.4和tasks3.5，executor按明确工件继续，随后作最终回归/GUI继承重启验证及独立复核。

- 2026-11-03：B3最终285测试+B4保护174测试0skip，analyze raw/unique50=38+12零新增，GUI/真实重启/正常构建及清理通过；owner验收通过并授权归档推送，实现526c311、归档be1094e，已推送origin/redesign-2026。接续F8 → F9，两份change四件套校验通过，F8派executor独立会话执行，F9排队。
