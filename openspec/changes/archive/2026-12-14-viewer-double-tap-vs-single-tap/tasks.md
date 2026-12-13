# Tasks

> 反向补档：代码已先行落地于提交 `12d9268`，本文件记录当时的实施与验证。

## 1. 定位

- [x] 1.1 复现并定位：`PhotoView` 对双击的两次点击都回调 `onTapUp`，两个查看器在该回调内切换外框，故双击出现两次切换。证据：`cover_viewer.dart:77`、`image_favorites_photo_view.dart:126`（修复前行号）。
- [x] 1.2 对照既有正确写法：`reader/gesture.dart:380-405` 的 200ms 待定点击。

## 2. 实现

- [x] 2.1 新增 `lib/components/deferred_tap.dart`：单击延迟触发，窗口内第二次点击取消，`dispose` 清理。
- [x] 2.2 封面查看器接入，`dispose` 中取消。
- [x] 2.3 图片收藏查看器接入，`dispose` 中取消。

## 3. 测试

- [x] 3.1 单元用例 4 条：单击延迟触发、双击不产生单击、间隔远的两次算两次、dispose 丢弃挂起。

## 4. 自检

- [x] 4.1 `fvm flutter analyze --fatal-infos --fatal-warnings` → 0 项。
- [x] 4.2 `fvm flutter test --no-pub test/components/deferred_tap_test.dart` → 4 通过 / 0 失败。

## 5. 真实入口验收

- [x] 5.1 macOS 实机：双击放大不再切换外框/详情视角；单击仍能切换（2026-12-14 owner 确认「双击冲突已修复」）。
