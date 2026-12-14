# architecture/ui-edges Specification

## Purpose

规定 feature 之间的 UI 依赖只能经由中立层（路由、动作注册表或注入的回调），禁止直接 import 另一个 feature 的页面或状态；架构检查的 allowlist 只许减少，新增跨 feature 边不得通过添加白名单条目放行。

## Requirements

### Requirement: UI 不得跨 feature 直接依赖

一个 feature 的 UI SHALL NOT 直接 import 另一个 feature 的页面或状态；跨 feature 的交互 MUST 经中立层（路由、动作注册表或注入的回调）。

#### Scenario: 从收藏打开搜索

- **WHEN** 用户在收藏页触发搜索
- **THEN** 调用经由中立层完成
- **AND** 收藏 feature 不再 import 搜索 feature 的页面

### Requirement: allowlist 只减不增

架构检查的 allowlist SHALL 只减不增；新增跨 feature 边 MUST NOT 通过添加白名单条目放行。

#### Scenario: 清理后的检查

- **WHEN** 架构检查运行
- **THEN** 通过
- **AND** allowlist 条目数比清理前少 4 条
