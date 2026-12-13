# Proposal

## Why

owner 在 macOS 实机验收 `reader-settings-save-under-popup` 时报告：双击缩放与单击切换详情视角冲突，双击被解释成两次单击。

根因：`PhotoView` 把双击的两次点击**都**回调给 `onTapUp`，而查看器在该回调里直接 `setState(() => isAppBarShow = !isAppBarShow)`。于是「双击放大」同时把外框/详情视角切了两次，视觉上等于没切或闪一下。

## What Changes

- 查看器内的单击动作 SHALL NOT 与双击缩放手势互相污染：一次双击 MUST NOT 产生任何单击动作。
- 单击仍要即时响应：延迟窗口 MUST 小于平台双击判定时长（本实现取 220ms）。
- 组件卸载时 MUST 取消尚未触发的单击，避免销毁后回调。
- 接入位置：封面查看器（`lib/features/comic_details/cover_viewer.dart`）与图片收藏查看器（`lib/features/image_favorites/image_favorites_photo_view.dart`）。

## Capabilities

### New Capabilities

- `components/viewer-tap-arbitration`: 规定基于 PhotoView 的查看器中单击与双击的仲裁。

### Modified Capabilities

无。

## Impact

- 新增 `lib/components/deferred_tap.dart`（`DeferredTap`），两个查看器各接入一处。
- 行为变化：单击切换外框会延迟约 220ms 生效；双击只缩放，不再触发切换。
- 不改 `pubspec.*`，不新增翻译词条。

## Out of Scope

- 不改 PhotoView 自身的双击缩放手感与缩放曲线。
- 不处理阅读器内的手势仲裁（`features/reader/gesture.dart` 已有独立的 200ms 待定点击逻辑）。
