import 'dart:async';

import 'package:flutter/services.dart';

import 'desktop_chrome.dart';

/// macOS bridge for the native standard window buttons
/// (`NSWindow.standardWindowButton(.closeButton)` and friends).
///
/// The side tab bar hides the independent title bar, so the native buttons move
/// into the floating sidebar panel's header row instead of being drawn by
/// Flutter: the flat native colours and the zoom button's Move & Resize / Fill
/// & Arrange / Enter Full Screen hover menu only exist while AppKit owns the
/// buttons (`design-spec.md` §4, §7.1). The bridge therefore carries two
/// things and nothing else: whether the buttons are hidden, and where the
/// close button's centre should sit.
typedef TrafficLightsNativeSetter = Future<void> Function(bool visible);
typedef TrafficLightsCenterAligner = Future<void> Function(Offset? center);

class DesktopTrafficLights {
  DesktopTrafficLights({
    TrafficLightsNativeSetter? setNativeVisible,
    TrafficLightsCenterAligner? setNativeCenter,
  }) : _setNativeVisible = setNativeVisible ?? _invokeNativeVisibility,
       _setNativeCenter = setNativeCenter ?? _invokeNativeCenter;

  static const String method = 'setTrafficLightsVisible';

  /// Moves the three standard buttons so the close button's centre lands on
  /// the requested window-content point; a `null` argument restores AppKit's
  /// own placement.
  static const String centerMethod = 'setTrafficLightsCenter';
  static const MethodChannel channel = MethodChannel('venera/method_channel');

  /// The bridge the sidebar headers align through. A pinned sidebar and the
  /// hover preview never stay mounted together, but the replacement header
  /// mounts before the old one is disposed; sharing one instance keeps the
  /// deduplicated centre state consistent across that hand-over
  /// (see `DesktopSidebarHeader`).
  static final DesktopTrafficLights shared = DesktopTrafficLights();

  final TrafficLightsNativeSetter _setNativeVisible;
  final TrafficLightsCenterAligner _setNativeCenter;
  bool? _lastVisible;
  Offset? _lastCenter;
  bool _centerSent = false;

  static Future<void> _invokeNativeVisibility(bool visible) =>
      channel.invokeMethod<void>(method, visible);

  static Future<void> _invokeNativeCenter(Offset? center) =>
      channel.invokeMethod<void>(
        centerMethod,
        center == null
            ? null
            : <String, double>{'x': center.dx, 'y': center.dy},
      );

  /// Applies [visible] on macOS only. Duplicate states are skipped so rebuilds
  /// do not spam the channel, and native failures degrade silently because the
  /// window remains fully usable through menu shortcuts and the drag area.
  void sync(bool visible) {
    if (!desktopShellIsMacOS) return;
    if (_lastVisible == visible) return;
    _lastVisible = visible;
    _send(() => _setNativeVisible(visible));
  }

  /// Asks AppKit to place the native close button's centre at [center] in
  /// window content coordinates (origin top-left, y growing down); `null`
  /// restores the default placement. All three buttons shift together, so the
  /// system's own horizontal spacing is preserved.
  ///
  /// macOS only; duplicates are skipped and native failures degrade silently
  /// because a window without the relocation is still fully usable.
  void alignCenter(Offset? center) {
    if (!desktopShellIsMacOS) return;
    if (_centerSent && _lastCenter == center) return;
    _centerSent = true;
    _lastCenter = center;
    _send(() => _setNativeCenter(center));
  }

  void _send(Future<void> Function() operation) {
    try {
      unawaited(
        operation().then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      );
    } catch (_) {
      // Best-effort native polish; never let a broken bridge break the shell.
    }
  }
}
