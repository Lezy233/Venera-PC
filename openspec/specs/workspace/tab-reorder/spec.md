# workspace/tab-reorder Specification

## Purpose

规定标签重排必须由 Flutter 的可重排列表载体实现，并明确插入槽位与最终位置的换算关系，禁止再手写拖动判定。

## Requirements

### Requirement: 标签重排使用框架载体

标签行 SHALL 由 `ReorderableListView`（或等价的可重排列表）承载，拖动 SHALL 由 `ReorderableDragStartListener` 之类的把手驱动，MUST NOT 再用手写的长按加位移阈值实现重排。

#### Scenario: 按下即拖

- **WHEN** 用户在一个标签上按下并立即移动指针
- **THEN** 标签进入拖动状态并跟随指针
- **AND** 松手后落在新位置

### Requirement: 索引语义必须换算

可重排列表给出的插入槽位 SHALL 换算为最终位置后再交给 `WorkspaceRecord.reorder`，MUST NOT 直接把槽位当最终位置使用。

#### Scenario: 向右移动一格

- **WHEN** 用户把第 0 个标签拖到第 1 个标签之后
- **THEN** 两个标签交换位置
- **AND** 持久化后的顺序与界面一致

### Requirement: 拖动载体不与既有交互冲突

标签重排由框架拖动载体承载后，双击空白新建、空白拖动窗口与漫画拖入 SHALL 保持可用；标签栏 MUST NOT 提供右键菜单或等价的重排菜单，竖向标签列表同样适用。

#### Scenario: 右键无菜单

- **WHEN** 用户在标签上点右键
- **THEN** 不出现标签移动菜单
- **AND** 不进入拖动状态

#### Scenario: 拖动之外交互仍生效

- **WHEN** 用户双击标签行空白区，或把漫画拖到标签行上
- **THEN** 分别执行既有新建标签与漫画后台打开语义，不被重排逻辑拦截
