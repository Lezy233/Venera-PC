# Tasks

> 前置：无。依赖清单来自 `ci-quality-gate-recovery` 2.5 的审计结论。

## 1. 现状

- [ ] 1.1 定位 allowlist 文件与 4 条边的登记位置（逐条给文件:行号）。
- [ ] 1.2 找出每条边的实际调用点：谁 import 了谁、在什么交互下触发。
- [ ] 1.3 对每条边判断可用的中立层（路由参数 / 动作注册表 / 回调注入），写成一行结论。

## 2. 实施（逐条，一条一提交）

- [ ] 2.1 `favorites→search`：改为经中立层，行为不变。
- [ ] 2.2 `reader→settings`：同上。
- [ ] 2.3 `search→favorites`：同上。
- [ ] 2.4 `settings→search`：同上。
- [ ] 2.5 从 allowlist 删除这 4 条（只减不增）。

## 3. 验证

- [ ] 3.1 架构检查通过，且 allowlist 条目数确实减少 4。
- [ ] 3.2 每条边的交互有用例或既有用例覆盖，证明行为等价。
- [ ] 3.3 `fvm flutter analyze --fatal-infos --fatal-warnings` 0 项；相关目录测试全绿。

## 4. 交付

- [ ] 4.1 `delivery.md`：4 条边的前后对比、allowlist 差分、命令与计数。
