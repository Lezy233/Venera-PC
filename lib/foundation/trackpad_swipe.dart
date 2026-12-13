import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Two-finger trackpad swipe used for Back/Forward navigation.
///
/// Only `PointerPanZoom*` events are observed. macOS trackpads report
/// two-finger scrolling, swipes and pinch zoom through pan-zoom events, so the
/// arbitration follows design §9.2 of `workspace-navigation-history`:
///
/// - a pinch (`|scale - 1| > 0.02`) cancels the gesture;
/// - vertical movement (`|dy| >= |dx|`) never navigates;
/// - at least 80 logical pixels of horizontal pan is required;
/// - navigation only happens when the current route is not the reader and the
///   gesture started within 24 logical pixels of a window edge;
/// - at most one callback per gesture, reset on `PointerPanZoomEnd`.
///
/// `PointerScrollEvent` (wheel / legacy trackpad scrolling) is intentionally
/// not observed, so it never triggers navigation.
class TrackpadSwipeDetector extends StatefulWidget {
  const TrackpadSwipeDetector({
    super.key,
    required this.child,
    required this.enabled,
    required this.isReaderRoute,
    required this.onBack,
    required this.onForward,
    this.edgeWidth = 24,
    this.distance = 80,
    this.scaleTolerance = 0.02,
  });

  final Widget child;

  /// Whether navigation may start now: availability, no modal, no tab drag.
  final bool Function() enabled;

  /// Whether the current route owns horizontal pan-zoom semantics (reader).
  final bool Function() isReaderRoute;

  final VoidCallback onBack;
  final VoidCallback onForward;

  /// Distance from a window's left/right edge that counts as an edge start.
  final double edgeWidth;

  /// Minimum horizontal pan before the gesture is a navigation candidate.
  final double distance;

  /// Pinch tolerance; any update beyond it cancels the gesture.
  final double scaleTolerance;

  @override
  State<TrackpadSwipeDetector> createState() => _TrackpadSwipeDetectorState();
}

class _TrackpadSwipeDetectorState extends State<TrackpadSwipeDetector> {
  Offset _pan = Offset.zero;
  double _startX = 0;
  double _windowWidth = 0;
  bool _tracking = false;
  bool _cancelled = false;
  bool _fired = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _windowWidth = MediaQuery.sizeOf(context).width;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerPanZoomStart: _start,
      onPointerPanZoomUpdate: _update,
      onPointerPanZoomEnd: _end,
      child: widget.child,
    );
  }

  void _start(PointerPanZoomStartEvent event) {
    _tracking = widget.enabled();
    _cancelled = !_tracking;
    _fired = false;
    _pan = Offset.zero;
    _startX = event.position.dx;
  }

  void _update(PointerPanZoomUpdateEvent event) {
    if (!_tracking || _cancelled) return;
    if ((event.scale - 1).abs() > widget.scaleTolerance) {
      _cancelled = true;
      return;
    }
    _pan = event.pan;
  }

  void _end(PointerPanZoomEndEvent _) {
    if (_tracking && !_cancelled && !_fired) {
      _evaluate();
    }
    _reset();
  }

  void _evaluate() {
    if (!widget.enabled()) return;
    final dx = _pan.dx;
    final dy = _pan.dy;
    // Vertical scrolling dominates: never a navigation swipe.
    if (dy.abs() >= dx.abs()) return;
    if (dx.abs() < widget.distance) return;
    // Exclusive conditions: non-reader route AND an edge start, both required.
    if (widget.isReaderRoute()) return;
    final edgeStart =
        _startX <= widget.edgeWidth ||
        (_windowWidth > 0 && _windowWidth - _startX <= widget.edgeWidth);
    if (!edgeStart) return;
    _fired = true;
    if (dx > 0) {
      widget.onBack();
    } else {
      widget.onForward();
    }
  }

  void _reset() {
    _tracking = false;
    _cancelled = false;
    _fired = false;
    _pan = Offset.zero;
  }
}
