# Spec Delta

## Purpose

对 `workspace/tab-reorder` 的增量修订：标签栏不再保留右键菜单，拖动是唯一的重排入口；双击空白新建、空白拖动窗口与漫画拖入继续可用。

## ADDED Requirements

### Requirement: 拖动载体不与既有交互冲突

标签重排由框架拖动载体承载后，双击空白新建、空白拖动窗口与漫画拖入 SHALL 保持可用；标签栏 MUST NOT 提供右键菜单或等价的重排菜单，竖向标签列表同样适用。

#### Scenario: 右键无菜单

- **WHEN** 用户在标签上点右键
- **THEN** 不出现标签移动菜单
- **AND** 不进入拖动状态

#### Scenario: 拖动之外交互仍生效

- **WHEN** 用户双击标签行空白区，或把漫画拖到标签行上
- **THEN** 分别执行既有新建标签与漫画后台打开语义，不被重排逻辑拦截

## REMOVED Requirements

### Requirement: 既有交互不被拖动吞掉

**Reason**: 原需求要求保留标签的 Move left / Move right 右键菜单，owner 决定删除该菜单。

**Migration**: 由 `拖动载体不与既有交互冲突` 取代；双击空白、窗口拖动与漫画拖入语义保持不变。
