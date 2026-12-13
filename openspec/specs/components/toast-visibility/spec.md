# components/toast-visibility Specification

## Purpose

规定提示消息（toast）的可见性契约：必须绘制在路由内容之上、定位在可见视口内、不拦截指针与键盘；并要求验收测试验证「绘制」而不是只验证「消息已发出」。

## Requirements

### Requirement: Toast 绘制在路由内容之上

提示消息 SHALL 绘制在当前路由内容之上，无论消息由普通页面还是由对话框发出。消息在屏幕上的可见区域 MUST NOT 被页面、对话框或模态遮罩覆盖。

#### Scenario: 对话框内触发的消息可见

- **WHEN** 用户在「跳转到页面」对话框中提交非法页码
- **THEN** 屏幕上出现「无效页码」提示
- **AND** 该提示不被对话框遮罩或页面内容覆盖

#### Scenario: 普通页面触发的消息可见

- **WHEN** 任一页面调用 `context.showMessage` 发出提示
- **THEN** 该提示在同一位置以相同样式出现

### Requirement: Toast 定位在可见视口内

提示消息的位置 SHALL 相对可见视口计算，其渲染矩形 MUST 完全落在视口内，不得因宿主层级或窗口尺寸变化而偏移、裁切或落到窗口外。

#### Scenario: 窄窗口下不越界

- **WHEN** 窗口宽度收窄到 900 逻辑像素以下并触发提示
- **THEN** 提示完整可见，左右与底部均不越界

### Requirement: Toast 不拦截输入

提示消息 MUST NOT 拦截指针事件、抢走键盘焦点或阻断 Escape 等既有快捷键；显示期间用户的点击与输入 SHALL 照常作用到底层控件。

#### Scenario: 提示显示期间点击底层按钮

- **WHEN** 提示正在显示，用户点击提示覆盖区域内的按钮
- **THEN** 该按钮的回调照常触发

#### Scenario: 提示不夺走焦点

- **WHEN** 提示出现时输入框处于聚焦状态
- **THEN** 主焦点仍在该输入框

### Requirement: 验收必须验证绘制

针对提示消息的自动化验收 SHALL 断言其被绘制在预期层级与位置，MUST NOT 仅断言消息回调被调用。

#### Scenario: 结构级断言

- **WHEN** 测试触发一条提示消息
- **THEN** 该消息的宿主 `Overlay` 就是根导航器（`Navigator.of(context, rootNavigator: true)`）的 `Overlay`
- **AND** 该消息不在页面的 `Scaffold` 子树内
- **AND** 其 element 树中只存在一个 `Navigator` 祖先，且该祖先即根导航器（出现第二个说明落进了嵌套/路由导航器）
- **AND** 其渲染矩形落在视口矩形内

> 说明：「零个 `Navigator` 祖先」与「插入根导航器 Overlay」在 Flutter 里互斥——`Overlay` 本身就是 `Navigator` 的子节点。因此本要求以「宿主 Overlay 身份 + 不在页面子树 + 唯一 Navigator 祖先是根」来等价表达「绘制在路由内容之上」。
