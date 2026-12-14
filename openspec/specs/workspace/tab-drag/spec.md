# workspace/tab-drag Specification

## Purpose

规定桌面标签栏中「拖动标签」与「移动窗口」的边界：拖动标签必须只改变标签顺序，桌面指针越过滑动阈值即开始重排而无需长按，窗口移动只能由显式的拖动区域触发，不得由标题栏内的任意拖动发起。

## Requirements

### Requirement: 拖动标签不移动窗口

在桌面平台上拖动标签 SHALL 只改变标签顺序，MUST NOT 触发窗口移动。

#### Scenario: macOS 上拖动标签

- **WHEN** 用户在 macOS 上按住标签并横向拖动
- **THEN** 标签按拖动方向换位
- **AND** 窗口位置不变

### Requirement: 桌面拖动无需长按

桌面指针的标签拖动 SHALL 在越过滑动阈值后立即开始，MUST NOT 要求先长按。

#### Scenario: 直接拖动

- **WHEN** 用户按住标签后立即移动指针（未长按）
- **THEN** 越过阈值即进入重排状态

### Requirement: 窗口移动只由显式拖动区触发

窗口移动 SHALL 只由显式的拖动区域（标题栏空白、交通灯旁）触发，MUST NOT 由标题栏内的任意拖动触发。

#### Scenario: 空白处拖动

- **WHEN** 用户在标签行空白处按下并拖动
- **THEN** 窗口跟随移动
