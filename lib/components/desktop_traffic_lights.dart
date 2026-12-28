import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'desktop_chrome.dart';

/// macOS bridge for the atomic state of the native standard window buttons
/// (`NSWindow.standardWindowButton(.closeButton)` and friends).
///
/// A single `setTrafficLightsState` channel call carries both visibility and
/// the near-zero-alpha overlay centers, so AppKit applies them inside one
/// `applyTrafficLightsState` pass and never exposes an intermediate frame
/// where native buttons are visible at alpha 1 on their default frames.
///
/// In the side tab bar form `DesktopSidebarHeader` draws the visible flat
/// traffic light dots; while any sidebar surface is visible, native buttons
/// are shown only as a near-zero-alpha hit layer over those dots (providing
/// AppKit's native hover menu and window actions). When the sidebar surface
/// is hidden (folded capsule or immersive reading) native buttons hide and
/// the overlay clears. The top tab bar form restores native default frames,
/// full alpha and visibility (`design-spec.md` §4, §7.1).
typedef TrafficLightsStateSetter =
    Future<void> Function(Map<String, Object?> payload);

class DesktopTrafficLights {
  DesktopTrafficLights({TrafficLightsStateSetter? setNativeState})
    : _setNativeState = setNativeState ?? _invokeNativeState;

  static const String method = 'setTrafficLightsState';
  static const String hoverEvent = 'trafficLightsHover';
  static const MethodChannel channel = MethodChannel('venera/method_channel');

  /// Whether the pointer is hovering any of the three invisible native
  /// traffic-light hit targets (pushed back by AppKit via [hoverEvent]).
  static final ValueNotifier<bool> hovered = ValueNotifier<bool>(false);
  static bool _hoverHandlerInstalled = false;

  /// Installs the incoming native→Dart hover listener on [channel] once.
  /// Unknown methods throw [MissingPluginException].
  static void ensureHoverHandler() {
    if (_hoverHandlerInstalled) return;
    _hoverHandlerInstalled = true;
    channel.setMethodCallHandler((call) async {
      if (call.method == hoverEvent) {
        final value = call.arguments;
        if (value is bool) hovered.value = value;
        return null;
      }
      throw MissingPluginException();
    });
  }

  final TrafficLightsStateSetter _setNativeState;
  bool _sent = false;
  bool? _lastVisible;
  List<Offset>? _lastCenters;

  static Future<void> _invokeNativeState(Map<String, Object?> payload) =>
      channel.invokeMethod<void>(method, payload);

  /// Applies visibility and overlay centers atomically on macOS only.
  ///
  /// [centers] must be `null` (no overlay) or exactly three dot centers
  /// (close, minimize, zoom); any other length is ignored without sending or
  /// mutating deduplication state. Deduplicates by `(visible, centers)` value
  /// snapshot (the first valid call always sends). Native failures are silent.
  void applyState({required bool visible, List<Offset>? centers}) {
    if (!desktopShellIsMacOS) return;
    ensureHoverHandler();
    if (centers != null && centers.length != 3) return;
    if (!visible || centers == null) hovered.value = false;
    final snapshot = centers == null ? null : List<Offset>.of(centers);
    if (_sent &&
        _lastVisible == visible &&
        listEquals(_lastCenters, snapshot)) {
      return;
    }
    _sent = true;
    _lastVisible = visible;
    _lastCenters = snapshot;
    final payload = <String, Object?>{
      'visible': visible,
      'centers': snapshot == null
          ? null
          : [
              for (final center in snapshot) {'x': center.dx, 'y': center.dy},
            ],
    };
    _send(() => _setNativeState(payload));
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
