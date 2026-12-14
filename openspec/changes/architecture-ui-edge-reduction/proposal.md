# Proposal

## Why

`ci-quality-gate-recovery` 2.5 的架构审计留下一笔未清的债（BACKLOG「已知债务」未勾选项）：allowlist 里仍有 4 条既有 UI 跨 feature 边——

`favorites→search`、`reader→settings`、`search→favorites`、`settings→search`

这些边让 feature 之间直接互相依赖，架构检查只能靠白名单放行。白名单越长，分层约束越形同虚设。

## What Changes

- 上述 4 条边的调用点 SHALL 改为经由既有的中立层（路由/动作注册表/回调注入），MUST NOT 让 UI 层直接 import 另一个 feature 的页面或状态。
- allowlist SHALL 相应缩减；缩减后架构检查仍须通过，MUST NOT 用新增白名单条目抵换。
- 每条边的改造 SHALL 有对应用例，证明行为不变。

## Capabilities

### New Capabilities

- `architecture/ui-edges`: 规定 feature 间 UI 依赖只能经由中立层，allowlist 只减不增。

### Modified Capabilities

无。

## Impact

- 影响 4 条边两端的调用点，可能涉及 `routing/app_navigation.dart`、`app_shell` 的动作注册与若干页面构造。
- 不改用户可见行为；不改数据格式。
- 风险：这些边承担真实交互（收藏页打开搜索、阅读器打开设置等），重构必须逐条验证行为等价。

## Out of Scope

- 不讨论非 UI 层（store/model）的依赖。
- 不新增架构工具；只清既有 4 条边。
