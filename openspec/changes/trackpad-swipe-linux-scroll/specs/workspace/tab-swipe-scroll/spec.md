# Spec Delta

## Purpose

规定在无法收到 pan-zoom 事件的平台上，如何用横向滚动增量实现前进/后退滑动手势。

## ADDED Requirements

### Requirement: 无 pan-zoom 平台的横向滑动

平台若不产生 `PointerPanZoom*`，横向双指滑动 SHALL 也能触发前进/后退；实现 MUST 基于 `PointerScrollEvent` 的横向增量累积，而非纵向滚动。

#### Scenario: Linux 双指横滑

- **WHEN** 用户在非阅读器页面用触控板横向双指滑动超过阈值
- **THEN** 触发一次后退（向右滑）或前进（向左滑）
- **AND** 方向指示器与 pan-zoom 平台表现一致

### Requirement: 纵向滚动不得误触发

纵向滚动 MUST NOT 触发导航，即使位移很大。

#### Scenario: 上下滚动

- **WHEN** 用户纵向滚动页面
- **THEN** 不发生前进或后退

### Requirement: 单次手势只触发一次

一次横向滑动 SHALL 最多触发一次导航回调；时间窗过后状态重置。

#### Scenario: 长距离滑动

- **WHEN** 用户一次滑动累计位移远超阈值
- **THEN** 只触发一次
