# Design

## 1. 现状

`PhotoView` 只提供 `onTapUp`，没有 `onDoubleTap` 回调；它内置的双击缩放与 `onTapUp` 之间没有互斥关系。两个查看器都在 `onTapUp` 里切换外框：

- `lib/features/comic_details/cover_viewer.dart:77`（修复前）
- `lib/features/image_favorites/image_favorites_photo_view.dart:126`（修复前）

因此双击 = 两次 `onTapUp` = 两次 `isAppBarShow = !isAppBarShow`。

`lib/features/reader/gesture.dart:380-405` 已有正确的写法：待定点击 + `200ms` 定时器，第二次点击落在窗口内则判定为双击。本 change 把同一思路抽成可复用组件。

## 2. 方案

新增 `lib/components/deferred_tap.dart`：

```dart
class DeferredTap {
  DeferredTap({this.delay = const Duration(milliseconds: 220)});
  void onTap(void Function() single); // 窗口内第二次点击 → 取消，不回调
  void cancel();
  void dispose();
}
```

- 单击：延迟 `delay` 后触发。
- 双击：第二次点击到达时取消挂起回调，把双击完全留给 `PhotoView` 的缩放。
- 卸载：`dispose()` 取消挂起计时器，避免销毁后回调。

## 3. 取舍

- **不采用**「改用 `RawGestureDetector` 抢占 tap 竞技场」：会与 PhotoView 内部的缩放/拖拽手势竞争，风险大且难验证。
- **不采用**「禁用 PhotoView 的双击缩放」：双击放大是用户预期行为。
- 代价是单击延迟 220ms。选 220ms 是因为 `reader/gesture.dart` 用 200ms、平台双击阈值通常 300ms；低于阈值保证单击不「黏」。

## 4. 风险

- 延迟感知：220ms 在鼠标点击上可感知但不明显；若 owner 觉得钝，可降到 180ms。
- 双击与两次快速单击在物理上不可区分，这是该方案的固有边界：任何在 220ms 内的第二次点击都会被当作双击。
