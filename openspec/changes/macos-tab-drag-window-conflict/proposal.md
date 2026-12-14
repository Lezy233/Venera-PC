# Proposal

## Why

owner 在 macOS 实机验收 `workspace-tab-management` 时报告：拖动标签时**实际移动的是整个窗口**，标签顺序不变。这个问题在本次改动之前就存在；Linux/niri 上长按拖动可用（手感很差但能拖）。

## What Changes

- 在 macOS 上拖动标签 SHALL 只重排标签，MUST NOT 移动窗口。
- 桌面指针拖动 SHALL 在越过滑动阈值后立即开始重排，MUST NOT 依赖长按（长按会被窗口自身的标题栏拖动抢走）。
- 窗口移动 SHALL 只由显式的拖动区（空白区 / 交通灯旁）触发，MUST NOT 由「标题栏区域的任意拖动」触发。
- 触屏/移动端的长按拖动语义保持不变。

## Capabilities

### New Capabilities

- `workspace/tab-drag`: 规定标签拖动的启动条件与「不得移动窗口」的边界。

### Modified Capabilities

无。

## Impact

- `macos/Runner/MainFlutterWindow.swift`：关闭 `isMovableByWindowBackground`。
- `lib/app_shell/workspace/workspace_tab_strip.dart`：标签的拖动改为水平拖动立即启动，长按仅保留给触屏。
- 不改数据格式、不新增文案。

## Out of Scope

- 拖动的手感（阈值、动画、吸附）留待后续；本 change 只解决「拖标签变成拖窗口」。
- Windows/Linux 的同类问题未在本次验证。
