# comics/author-blacklist Specification

## Purpose

规定作者解析黑名单的来源与匹配方式：内置默认项只读展示，用户自定义项可增删并恢复默认，归一化后按整词比较；命中黑名单的起始括号组必须跳过，黑名单为空时回退到既有规则。

## Requirements

### Requirement: 跳过黑名单中的组

解析作者时，标题起始括号组若命中黑名单（归一化后比较），SHALL 被跳过并继续检查下一组。

#### Scenario: 体裁组被跳过

- **WHEN** 标题为 `[遊戲CG][NEKOPARA After][有碼]`，且「遊戲CG」在黑名单中
- **THEN** 解析结果为 `NEKOPARA After`

### Requirement: 黑名单可由用户维护

用户 SHALL 能在设置中查看内置黑名单、添加或删除自定义词条，并可恢复默认；改动 MUST 立即生效且重启后保持。

#### Scenario: 添加词条后立即生效

- **WHEN** 用户添加一个词条并返回列表页
- **THEN** 后续解析立即使用新词条
- **AND** 重启后该词条仍在

### Requirement: 黑名单为空时回退

用户黑名单为空时，解析 SHALL 回退到内置黑名单的现有行为，MUST NOT 因缺少用户词条而返回 null。

#### Scenario: 空表

- **WHEN** 用户黑名单为空
- **THEN** 解析结果与未引入该功能前一致
