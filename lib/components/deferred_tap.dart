import 'dart:async';

/// Turns a stream of taps into "single tap" callbacks that a double tap cancels.
///
/// `PhotoView` reports every tap through `onTapUp`, so a double tap (which zooms)
/// also arrives as two single taps. Without this, tapping twice to zoom would
/// toggle the surrounding chrome twice — or, as reported on macOS, switch the
/// detail view once per tap.
///
/// Call [onTap] from `onTapUp`; the callback runs after [delay] unless a second
/// tap arrives inside that window, in which case the pending one is dropped and
/// the gesture is left to the double-tap handling (zoom).
class DeferredTap {
  DeferredTap({this.delay = const Duration(milliseconds: 220)});

  /// How long to wait for a possible second tap.
  ///
  /// Kept below the platform's own double-tap timeout so a single tap still
  /// feels immediate; `reader/gesture.dart` uses 200ms for the same reason.
  final Duration delay;

  Timer? _timer;

  bool get hasPendingTap => _timer?.isActive ?? false;

  void onTap(void Function() single) {
    if (hasPendingTap) {
      // Second tap inside the window: this was a double tap, not two singles.
      cancel();
      return;
    }
    _timer = Timer(delay, () {
      _timer = null;
      single();
    });
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() => cancel();
}
