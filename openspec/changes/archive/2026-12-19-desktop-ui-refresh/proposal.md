# Proposal

## Why

Venera-PC 的界面大量沿用移动端时代的组件与交互习惯，owner 在实机走查中集中反馈了四类问题：

1. **设置难找且层级套娃**：分类按代码模块命名（Explore / APP / …）；「标签栏位置」藏在 APP 分类里；三级设置靠右栏 push 越套越深；没有设置搜索。
2. **设置行信息密度与对齐失衡**：宽屏下一行一个设置项，标签贴最左、控件贴最右，扫视距离横跨整屏；二选一/三选一的控件形态全凭历史实现（下拉、开关混用）；开关有的居中有的靠右；内容区限宽后滚动条跑到了内容边缘；分组之间缺少视觉区分。
3. **视觉风格不统一、圆角与动效不彻底**：桌面点击带触屏涟漪；共享组件默认零圆角；侧栏硬切无过渡；侧栏与内容区分不清；选中态是贴边直角块 + 左侧色条；菜单与页面同色无边界；圆角仍是标准圆弧而非现代应用的超椭圆连续圆角。
4. **壳层与导航冗余**：壳层已有前进/后退，页面与搜索栏仍各自再画返回键；侧栏折叠后侧栏开关/后退/前进消失；详情页内容集中在左半边；纵向标签侧栏顶部多出一个与固定入口语义重复的「新建标签」按钮；快捷键设置一项占两行、密度过低、还保留与逐键删除重复的「清除快捷键」。

owner 明确方向（2026-12-18 ~ 2026-12-19 多轮验收）：桌面优先、不维护移动端分叉；放弃「锐利网格」；参考 Zen Browser 侧栏与 Bennu 快捷键布局；全部验收通过后要求补一份 openspec change 记录并归档。

## What Changes

- **设计契约**：`design-spec.md` 升到 v0.6，新增圆角默认/超椭圆形状、无涟漪指针反馈、侧栏过渡、侧栏悬浮面板与内嵌圆角选中态、折叠悬浮导航组、返回按钮去重、菜单浮层表面、设置控件语义/行布局/滚动条/搜索/浮动面板、宽屏详情居中、快捷键单行与重置条件等规则，并登记 E-01 ~ E-15 例外。
- **全局默认**：`ThemeData.splashFactory = NoSplash`；共享组件默认圆角 `AppRadius.md`；侧栏收起/展开 `AppMotion.emphasized`（250ms，减少动画零时长，拖拽不加动画）。
- **超椭圆形状层**：新增 `lib/design_system/shapes.dart`（`RoundedSuperellipseBorder` 辅助 + `appSurface`/`appClipRRect` 等），两批迁移全仓可见圆角（共享组件、壳层、设置、内容区）；`AppRadius.*` 数值不变。
- **设置重构**：
  - 8 个分类按用户任务重排为 Reading / Appearance & Layout / Explore & Search / Favorites / Network / App & Data / Keyboard shortcuts / About & Advanced；Workspace 组（标签栏位置、关闭标签后、应用启动）移到 Appearance & Layout。
  - `SettingRow`：标签列 + 固定 260 宽控件列，统一右对齐；2–3 个短标签选项改分段控件（2 项 ≤12 / 3 项 ≤6 字符），4+ 或长标签保留下拉；Slider/Callback/PopupWindow 行迁入同一语义；复合设置行（夜间调光）对齐同一控件列。
  - `SettingGroup` 分组面板（`contentSurfaceRaised` + `AppRadius.lg` + 1px 边 + 组内分隔线 + 组间 24）；内容限宽 800 居中，滚动条贴设置面板右缘；阅读模式方案行改为单行对齐。
  - 第三层设置不再右栏 push，统一居中浮动面板（≤640 宽、≤80% 高、标题+关闭、Esc/遮罩关闭、面板内嵌套导航、面板入口剥离自身外层 chrome）。
  - 新增设置搜索：`settings_catalog.dart` 统一描述清单（约 120 条，含别名与选项文案）+ 覆盖守卫测试 + 左栏搜索框（Ctrl/Cmd+K 聚焦、Esc 清空）+ 点击结果切页滚动并短暂高亮。
  - 菜单浮层统一 `floating_menu.dart`（圆角 lg + 1px 边 + `contentSurfaceRaised` + 浮起阴影 + 圆角高亮）；`Select` 与「当前方案」下拉（`SelectField`）共用。
- **壳层与侧栏**：侧栏三形态改悬浮面板；侧栏/设置分类/收藏分组选中态改内嵌圆角块并统一 0.36 透明度；纵向标签删除独立「新建标签」行；折叠侧栏保留左上角悬浮导航胶囊（侧栏开关/后退/前进）并给内容顶部让出 52 留白；桌面壳层提供前进/后退时页面与搜索栏不再渲染自身返回键；详情页宽屏内容收进居中 960 列（滚动视口仍整宽）。
- **快捷键设置**：单行高密度布局（动作名 | 键位胶囊 | 「+」图标按钮 | 重置），去掉「清除快捷键」按钮；行内重置与顶栏全部重置仅在绑定偏离当前平台默认方案时可用。
- **修复**：`logs.dart` 的 ScrollController 生命周期泄漏；「夜间调光」开关与设置控件列对齐。

## Capabilities

### Modified Capabilities

- `design-system/desktop-shell`：侧栏悬浮面板与圆角选中态、折叠悬浮导航组、返回按钮去重、菜单浮层表面、无涟漪与过渡动效、宽屏详情居中限宽。
- `design-system/tokens`：超椭圆圆角形状规则与新增布局/语义 token。
- `settings/navigation`：按用户任务重排的 8 个分类 + 设置搜索 + 设置行布局与控件语义 + 分组面板与滚动规则。
- `settings/inplace-editing`：移除「宽屏就地编辑」，改为「第三层设置浮动面板」。
- `shell/shortcuts`：去掉清除快捷键按钮、重置仅在偏离默认时可用、设置页单行高密度布局。
- `shell/bookshelf-workspace`：侧栏悬浮面板、折叠态浮在三按钮与内容顶部避让。
- `workspace/vertical-tabs`：取消独立新建标签行、固定入口置顶、标签行圆角选中态。

## Impact

- 设计契约与例外清单：`design-spec.md`（v0.4 → v0.6，E-01 ~ E-15）。
- 代码：`lib/design_system/`、`lib/components/`、`lib/features/settings/`、`lib/features/comic_details/` 等约 110 个源文件；新增 `shapes.dart`、`floating_menu.dart`、`panel_host.dart`、`settings_catalog.dart`、`settings_jump.dart`、`settings_panel.dart`。
- 测试：新增 21 个测试文件、更新约 30 个既有测试；`flutter analyze --fatal-infos --fatal-warnings` 0 项；`tool/test.sh` 全量 6088 通过 / 150 跳过 / 0 失败；`pubspec.lock` 零改动。
- 已知遗留（已登记 design-spec 例外）：InputDecoration 边框与第三方拖拽代理保留圆弧；横向标签条/移动导航栏未纳入本轮选中态统一；部分 off-scale 圆角字面量只换形状未改数值（E-05）。
