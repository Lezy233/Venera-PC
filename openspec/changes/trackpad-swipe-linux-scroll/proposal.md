# Proposal

## Why

`workspace-navigation-history` 的手势只处理 `PointerPanZoom*`，那是 macOS 触控板与 Windows 精密触摸板的事件形态。Linux（GTK embedder）不发 pan-zoom：`2026-12-13` 的 N2a 实测里注入滚动只得到 `PointerScrollEvent`（`dx=0, dy=53`）。

但 owner 指出 Linux 上浏览器能用双指滑动前进/后退——那是浏览器自己处理 libinput 手势，或者读到**横向滚动**。我们当时只注入了竖向滚轮，**没有测横向双指滑动**，因此「Linux 无法实现」这个结论下得太早。

## What Changes

- Linux 上 SHALL 支持用横向双指滑动触发前进/后退，行为与 macOS 手势一致（含 Firefox 式方向指示器）。
- 实现方式：在无 pan-zoom 的平台，累积 `PointerScrollEvent` 的**横向**增量（时间窗内求位移），达到阈值且水平主导时触发；与 pan-zoom 路径互斥，同一平台只用一条。
- 阈值与时间窗 SHALL 由实测数据确定，不得凭感觉取值。
- 既有约束保持：非阅读器路由、单次手势最多一次回调、纵向滚动不触发、模态/标签拖拽期间不触发。

## Capabilities

### New Capabilities

- `workspace/tab-swipe-scroll`: 规定无 pan-zoom 平台上的横向滚动滑动手势。

### Modified Capabilities

- `workspace/tab-drag`：拖动标签的边界不变；新增手势来源不改变该契约。

## Impact

- 影响 `lib/foundation/trackpad_swipe.dart`（新增滚动累积路径）与其测试。
- 不改 macOS/Windows 现有路径。
- 风险：横向滚动容器（如收藏横向栏、阅读器）会与手势抢同一批事件；必须沿用阅读器排除，并考虑「控件本身可横向滚动时不触发」。

## Out of Scope

- 不做 Linux 上的 libinput 原生手势（需要平台通道，收益不明）。
- 不改 Windows 的 pan-zoom 路径。
