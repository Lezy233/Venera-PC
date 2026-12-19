import 'dart:async';

import 'package:flutter/services.dart';

import 'desktop_chrome.dart';

/// Native macOS window-button visibility channel.
///
/// The side tab bar hides the independent title bar on macOS and folds the
/// sidebar header into the native traffic-light strip. The native side owns
/// the standard window buttons (`standardWindowButton(.closeButton)` and
/// friends), so Dart asks it to show or hide them as the sidebar surface
/// appears and disappears.
typedef TrafficLightsNativeSetter = Future<void> Function(bool visible);

/// Native macOS window-button placement channel.
///
/// [centerY] is the requested vertical center measured in logical points
/// below the top of the window content; `null` restores the native default
/// placement. Used while the sidebar header sits inside the inset floating
/// panel so its controls and the traffic lights share one horizontal center
/// line (`design-spec.md` §4, §7.1).
typedef TrafficLightsNativeAligner = Future<void> Function(double? centerY);

class DesktopTrafficLights {
  DesktopTrafficLights({
    TrafficLightsNativeSetter? setNativeVisible,
    TrafficLightsNativeAligner? alignNative,
  }) : _setNativeVisible = setNativeVisible ?? _invokeNative,
       _alignNative = alignNative ?? _invokeNativeAlign;

  static const String method = 'setTrafficLightsVisible';
  static const String alignMethod = 'setTrafficLightsVerticalCenter';

  /// Key of the [alignMethod] argument map holding the requested center.
  static const String alignCenterKey = 'centerY';
  static const MethodChannel channel = MethodChannel('venera/method_channel');

  final TrafficLightsNativeSetter _setNativeVisible;
  final TrafficLightsNativeAligner _alignNative;
  bool? _lastVisible;
  bool _alignmentSent = false;
  double? _lastCenterY;

  static Future<void> _invokeNative(bool visible) =>
      channel.invokeMethod<void>(method, visible);

  static Future<void> _invokeNativeAlign(double? centerY) =>
      channel.invokeMethod<void>(alignMethod, {alignCenterKey: centerY});

  /// Applies [visible] on macOS only. Duplicate states are skipped so rebuilds
  /// do not spam the channel, and native failures degrade silently because the
  /// window remains fully usable through menu shortcuts and the drag area.
  void sync(bool visible) {
    if (!desktopShellIsMacOS) return;
    if (_lastVisible == visible) return;
    _lastVisible = visible;
    _send(() => _setNativeVisible(visible));
  }

  /// Applies [centerY] on macOS only, with the same deduplication and
  /// best-effort failure handling as [sync]. `null` restores the native
  /// placement, and is a no-op until some placement was sent.
  void align(double? centerY) {
    if (!desktopShellIsMacOS) return;
    if (!_alignmentSent && centerY == null) return;
    if (_alignmentSent && _lastCenterY == centerY) return;
    _alignmentSent = true;
    _lastCenterY = centerY;
    _send(() => _alignNative(centerY));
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
