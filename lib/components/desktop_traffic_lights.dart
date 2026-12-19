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
///
/// The channel owns visibility only: the sidebar panel keeps no top inset in
/// this form, so the header's own control row already centers on the native
/// buttons' default center line and nothing moves them
/// (`design-spec.md` §4, §7.1).
typedef TrafficLightsNativeSetter = Future<void> Function(bool visible);

class DesktopTrafficLights {
  DesktopTrafficLights({TrafficLightsNativeSetter? setNativeVisible})
    : _setNativeVisible = setNativeVisible ?? _invokeNative;

  static const String method = 'setTrafficLightsVisible';
  static const MethodChannel channel = MethodChannel('venera/method_channel');

  final TrafficLightsNativeSetter _setNativeVisible;
  bool? _lastVisible;

  static Future<void> _invokeNative(bool visible) =>
      channel.invokeMethod<void>(method, visible);

  /// Applies [visible] on macOS only. Duplicate states are skipped so rebuilds
  /// do not spam the channel, and native failures degrade silently because the
  /// window remains fully usable through menu shortcuts and the drag area.
  void sync(bool visible) {
    if (!desktopShellIsMacOS) return;
    if (_lastVisible == visible) return;
    _lastVisible = visible;
    _send(() => _setNativeVisible(visible));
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
