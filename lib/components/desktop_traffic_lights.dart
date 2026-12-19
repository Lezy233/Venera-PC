import 'dart:async';

import 'package:flutter/services.dart';

import 'desktop_chrome.dart';

/// Native macOS window-button visibility channel.
///
/// The side tab bar hides the independent title bar on macOS, so the native
/// standard window buttons (`standardWindowButton(.closeButton)` and friends)
/// stay hidden for the whole form while `DesktopSidebarHeader` draws flat
/// traffic light dots of its own (`design-spec.md` §4, §7.1). Switching back
/// to the top tab bar restores the native buttons.
///
/// The channel owns visibility only: no method moves or restyles the native
/// buttons.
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
