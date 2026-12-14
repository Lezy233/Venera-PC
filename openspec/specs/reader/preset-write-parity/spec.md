# reader/preset-write-parity Specification

## Purpose

规定阅读方案（preset）写入与读取的可用性必须一致：任何能被写入的层，都能被同一条读取路径读到。

## Requirements

### Requirement: 写入不得绕过层可用性

向方案层写入阅读偏好时，写入路径 SHALL 与普通写入一致地维护目标层的 `enabled` 标记，MUST NOT 提前返回绕过它。

#### Scenario: 选中方案后写入

- **WHEN** 用户选中一套阅读方案并修改一条受影响的设置
- **THEN** 该值被写入方案层
- **AND** 该层被标记为可用

### Requirement: 能写就能读

读取阅读偏好时，其层可用性判定 SHALL 与写入路径使用同一套规则；MUST NOT 出现「写入成功但读取被门挡住」的情况。

#### Scenario: 写入后立即读回

- **WHEN** 一次写入成功返回
- **THEN** 用同一个 store 读回该键时得到刚写入的值

### Requirement: 方案与漫画覆盖互不污染

切换方案 MUST NOT 让另一层的值被错误读取或覆盖。

#### Scenario: 切回默认方案

- **WHEN** 用户从某方案切回默认
- **THEN** 读到的是默认层的值
- **AND** 前述方案的写入不影响默认层
