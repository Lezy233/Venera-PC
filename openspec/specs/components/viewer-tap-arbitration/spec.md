# components/viewer-tap-arbitration Specification

## Purpose

规定基于 PhotoView 的图片查看器中，单击动作与双击缩放之间的仲裁：双击只负责缩放，不得连带触发任何单击动作；单击在双击判定窗口之外触发，保持即时可用；组件卸载时不得留下未触发的单击回调。

## Requirements

### Requirement: 双击不产生单击

查看器内的双击手势 SHOULD 只承担缩放；它 MUST NOT 触发任何单击动作（例如切换外框、切换详情视角）。

#### Scenario: 双击放大

- **WHEN** 用户在查看器中连续两次点击同一位置以放大图片
- **THEN** 图片被放大
- **AND** 外框/详情视角的显示状态不发生任何变化

### Requirement: 单击保持可用

单击动作 SHALL 在双击判定窗口之外触发，窗口长度 MUST 小于平台双击判定时长。

#### Scenario: 单击切换外框

- **WHEN** 用户单击一次并等待超过判定窗口
- **THEN** 外框/详情视角切换一次

### Requirement: 卸载后不回调

组件卸载时，尚未触发的单击回调 MUST NOT 再执行。

#### Scenario: 卸载丢弃挂起点击

- **WHEN** 用户单击后立即离开该页面
- **THEN** 不出现「页面已销毁仍回调」的错误
