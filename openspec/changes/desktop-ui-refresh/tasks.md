# Tasks

> 环境：`tool/test.sh` 跑全量测试（含 `LD_LIBRARY_PATH`）；`fvm flutter analyze --no-pub --fatal-infos --fatal-warnings`。
> 状态：全部完成，owner 2026-12-19 验收通过（「全部验收通过，归档并 git commit」）。
> 提交链：`5bc8b14`（契约）→ `495f97a`（设计基础）→ `b80e615`（设置重构）→ `86ec21d`（壳层）→ `b590671`（详情宽屏）→ `d03d376`（快捷键）→ `c0add6c`（超椭圆内容区）→ `9071c12`（夜间调光对齐）。

## 1. 设计契约与全局默认

- [x] 1.1 修订 `design-spec.md`：放弃「锐利网格」改默认圆角、无涟漪指针反馈、侧栏过渡、返回按钮去重、设置控件语义与行布局、宽屏详情规则、菜单表面、悬浮侧栏与折叠导航组、超椭圆形状（v0.4 → v0.6），登记 E-01 ~ E-15。备注：`5bc8b14`。
- [x] 1.2 `ThemeData` 设置 `splashFactory: NoSplash.splashFactory`；共享组件默认圆角改 `AppRadius.md`（全宽 Appbar/全屏 Blur 显式保留零圆角）。备注：`495f97a`。
- [x] 1.3 侧栏收起/展开补 250ms `easeOutCubic` 过渡；`MediaQuery.disableAnimationsOf` 零时长；拖拽 resize 不加动画。备注：`86ec21d`。
- [x] 1.4 新增 `lib/design_system/shapes.dart` 封装 `RoundedSuperellipseBorder` 辅助；`AppRadius.*` 数值不变。备注：`495f97a`。

## 2. 设置行、控件与分组

- [x] 2.1 `SettingRow`：label 列 + 固定 260 宽控件列右对齐；窄于 480 堆叠；Slider 全宽行 + 数值；`AppSizes.settingsControlColumnWidth`。备注：`b80e615`。
- [x] 2.2 `SelectSetting` 2–3 短标签选项改分段控件（2 项 ≤12 / 3 项 ≤6 字符预算），其余下拉；`SwitchSetting` 整行点击单次切换；滑块/回调/弹窗行迁 SettingRow。备注：`b80e615`。
- [x] 2.3 设置详情区限宽 800 居中且滚动条贴右栏视口右缘（`SettingsScrollBody` 占满视口、约束在滚动内容内）。备注：`b80e615`。
- [x] 2.4 `SettingGroup` 分组面板（`contentSurfaceRaised` + `AppRadius.lg` + 1px 边 + 组内分隔线 + 组间 24）；8 个分类页接入；`SettingPartTitle` 去底线。备注：`b80e615`。
- [x] 2.5 `logs.dart` ScrollController 泄漏修复；`SettingPartTitle` 大字号溢出修复。备注：`b80e615`。

## 3. 设置信息架构、搜索与第三层浮动面板

- [x] 3.1 分类按用户任务重排为 8 个；Workspace 三行移入 Appearance & Layout；翻译补 zh_CN/zh_TW。备注：`b80e615`。
- [x] 3.2 `settings_catalog.dart` 统一描述清单（约 120 条，含别名与选项文案）+ 源文件扫描覆盖守卫测试；`searchSettings` 多词全匹配、标题优先。备注：`b80e615`。
- [x] 3.3 左栏搜索框（`Search settings`、Ctrl/Cmd+K 聚焦、Esc 清空）、结果列表、空状态 `No settings found`。备注：`b80e615`。
- [x] 3.4 点击结果切页并滚动到目标设置行 + 短暂高亮（`SettingsJumpController` + 懒加载 seek；减少动画零时长）。备注：`b80e615`。
- [x] 3.5 `settings_panel.dart` 共享浮动面板（≤640×≤80%、圆角 12、1px 边、浮起阴影、标题+关闭、Esc/遮罩关闭、面板内嵌套导航、compact 全屏）；`PanelHostScope` 剥离入口页外层 chrome。备注：`b80e615`。
- [x] 3.6 管理方案、探索页面、网络弹窗、更新日志、赞助、调试、日志、远程存储设置、自定义图像处理等三级入口全部迁移到浮动面板。备注：`b80e615`。
- [x] 3.7 `floating_menu.dart` 统一菜单浮层 + `SelectField`；「当前方案」下拉与 `Select` 共用规则。备注：`b80e615`。

## 4. 返回键去重与详情页宽屏布局

- [x] 4.1 `shellProvidesPageBack(context)` + `DesktopChromeScope.providesPageBack`；`Appbar`/`SliverAppbar`/设置左栏/history/local/reorder/搜索栏在桌面壳层内隐藏自身返回键；compact/模态/独立保留。备注：`86ec21d`。
- [x] 4.2 `AppSizes.detailsContentMaxWidth = 960`；`ComicPage` 内容收进居中列，滚动视口整宽；≤960 保持全宽。备注：`b590671`。

## 5. 侧栏视觉重构

- [x] 5.1 侧栏三形态悬浮面板（内嵌 8、圆角 12、1px 边、`contentSurfaceRaised`、预览/覆盖浮起阴影）；子组件不铺不透明底；内容偏移逻辑不变。备注：`86ec21d`。
- [x] 5.2 纵向标签 / 设置分类 / 收藏分组选中态改内嵌圆角块（水平 margin 8、`AppRadius.md`、`accentContainer` @0.36、hover 叠加、键盘焦点描边），去掉左侧色条与贴边直角块。备注：`86ec21d`。
- [x] 5.3 纵向标签侧栏删除独立「新建标签」行（`vertical-tab-new`）；固定五入口置顶；双击空白新建保留。备注：`86ec21d`。
- [x] 5.4 折叠侧栏左上角悬浮导航胶囊（`DesktopFloatingNavCluster`，高 36、pill、`contentSurfaceHigh`、浮起阴影）；内容顶部避让 52；展开/预览可见时与侧栏头部互斥不并存；沉浸隐藏。备注：`86ec21d`。

## 6. 快捷键设置与细节修复

- [x] 6.1 快捷键行单行高密度布局（动作名 | 键位胶囊 | `+` 图标按钮 | 重置）；去掉第二行「添加键位」文本按钮。备注：`d03d376`。
- [x] 6.2 移除「清除快捷键」按钮；删键位由胶囊自身删除完成。备注：`d03d376`。
- [x] 6.3 行内重置与顶栏「全部重置」仅在绑定与当前平台默认方案不一致时可点，一致时禁用变灰。备注：`d03d376`。
- [x] 6.4 「夜间调光」开关行改与 `SettingRow` 同几何（16 内边距、48 最小高、260 控件列右对齐），整行与开关单次切换。备注：`9071c12`。

## 7. 超椭圆圆角全量迁移

- [x] 7.1 第一批：`lib/components/**`、`lib/features/settings/**`、`vertical_tab_list`/`workspace_tab_strip` 可见圆角迁移；测试断言更新。备注：`495f97a` / `b80e615` / `86ec21d`。
- [x] 7.2 第二批：内容区 40 个文件迁移（comic_details / comic_widgets / favorites / image_favorites / reader / search / sync 等）；`comic_card_shape_test` 新增。备注：`c0add6c`。
- [x] 7.3 不可迁移项登记例外（InputDecoration、第三方拖拽代理、单边无圆角）；`sidebar_sections_test` 断言更新。备注：`c0add6c`。

## 8. 验证与交付

- [x] 8.1 `fvm flutter analyze --no-pub --fatal-infos --fatal-warnings` = 0 项；`fvm dart format` 改动文件干净；`git diff --check` 干净。备注：最终验证通过。
- [x] 8.2 `tool/test.sh` 全量 6088 通过 / 150 跳过 / 0 失败；`pubspec.lock` 零改动。备注：2026-12-19 全量复跑。
- [x] 8.3 owner 2026-12-19 实机验收通过；按功能拆分为 8 个提交并归档本 change。备注：见文首提交链。
