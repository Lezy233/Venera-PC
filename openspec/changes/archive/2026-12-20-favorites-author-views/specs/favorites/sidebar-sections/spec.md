# Spec Delta

## Purpose

对 `favorites/sidebar-sections` 的增量修订：现有设计与业务保护不再要求保留旧 F10 作者栏三态与排序，改为遵循 `favorites/author-views`。

## MODIFIED Requirements

### Requirement: 现有设计与业务保护

新增UI MUST 遵守 design-spec.md，使用现有 token 与主题语义角色，MUST NOT 扩大为整体美化。新文案 MUST `.tl` 并提供 zh_CN/zh_TW。最窄侧栏、窄窗与大文字 MUST 保留可用标题、摘要和独立管理入口，不溢出；减少动画偏好 MUST 生效。收藏右键/菜单、来源配置、作者/标签筛选 MUST 保持；作者分组与跨收藏夹作者筛选遵循 `favorites/author-views`，旧 F10 作者栏三态与排序不再要求保留。

#### Scenario: 窄栏大字与深色主题

- **WHEN** 使用160宽侧栏或390宽窗口、1.6文字和深色主题，收起含长名称当前项的组
- **THEN** 当前名称可完整获取、组头和菜单可分别操作，无布局溢出，焦点和选中状态可见，业务状态不变
