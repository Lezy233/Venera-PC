# Delivery — desktop-ui-refresh

> 状态：实现完成，owner 2026-12-19 实机验收通过并授权提交/归档。分支 `ui/desktop-defaults-refactor`。
> 提交链：`5bc8b14`（契约与例外清单）→ `495f97a`（设计基础/全局默认）→ `b80e615`（设置重构）→ `86ec21d`（壳层）→ `b590671`（详情宽屏）→ `d03d376`（快捷键）→ `c0add6c`（超椭圆内容区）→ `9071c12`（夜间调光对齐）。

## 改动摘要

- 设计契约：`design-spec.md` 升到 v0.6（超椭圆圆角、无涟漪反馈、侧栏悬浮面板与内嵌圆角选中态、折叠悬浮导航组、返回按钮去重、菜单浮层表面、设置控件语义/行布局/滚动条/搜索/浮动面板、宽屏详情居中、快捷键单行与重置条件），例外 E-01 ~ E-15。
- 新文件：`lib/design_system/shapes.dart`、`lib/components/floating_menu.dart`、`lib/components/panel_host.dart`、`lib/features/settings/settings_catalog.dart`、`settings_jump.dart`、`settings_panel.dart`；新增 21 个测试文件。
- 设置：8 个用户任务分类重排、`SettingRow`/分段控件/`SettingGroup`/`SettingsScrollBody`、统一描述清单 + 搜索 + 跳转高亮、第三层居中浮动面板、`SelectField` 与「当前方案」下拉共用浮层菜单。
- 壳层：悬浮侧栏面板、250ms 收展过渡、纵向标签去独立新建行、折叠悬浮导航胶囊与内容顶部让位、页面/搜索栏返回键去重、详情页宽屏居中 960。
- 全局：NoSplash 无涟漪、共享组件默认圆角、超椭圆圆角全量迁移（例外：InputBorder、第三方拖拽代理、无圆角边框）、`logs` ScrollController 泄漏修复、夜间调光开关对齐。

## 验证

- `fvm flutter analyze --no-pub --fatal-infos --fatal-warnings` = 0 项。
- `tool/test.sh` 全量 = **6088 passed / 150 skipped / 0 failed**。
- `pubspec.lock` 零差异；`openspec validate --specs --strict` 归档后通过。
- 人工验收：owner 2026-12-19 多轮实机反馈全部通过（「全部验收通过，归档并 git commit」）。
