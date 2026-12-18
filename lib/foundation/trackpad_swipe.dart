import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Two-finger trackpad swipe used for Back/Forward navigation.
///
/// Only `PointerPanZoom*` events are observed. macOS trackpads report
/// two-finger scrolling, swipes and pinch zoom through pan-zoom events, so the
/// arbitration follows design §9.2 of `workspace-navigation-history`:
///
/// - a pinch (`|scale - 1| > 0.02`) cancels the gesture;
/// - vertical movement (`|dy| >= |dx|`) never navigates;
/// - at least 80 logical pixels of horizontal pan is required;
/// - any start position inside the content area is accepted;
/// - the reader route is excluded from tracking from the start and on every
///   update, so it never shows the indicator or navigates;
/// - at most one callback per gesture, reset on `PointerPanZoomEnd`.
///
/// While a horizontal swipe is in progress a Firefox-style circular arrow
/// indicator fades in on the side the navigation would come from: back on the
/// left with a left arrow, forward on the right with a right arrow. Its size
/// and opacity follow `|dx| / distance`; it fades out when the gesture is
/// released below the threshold and lingers briefly after a successful swipe.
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
    this.distance = 80,
    this.scaleTolerance = 0.02,
  });

  /// Key of the circular arrow indicator, exposed for tests and tooling.
  static const indicatorKey = ValueKey('trackpad-swipe-indicator');

  final Widget child;

  /// Whether navigation may start now: availability, no modal, no tab drag.
  final bool Function() enabled;

  /// Whether the current route owns horizontal pan-zoom semantics (reader).
  final bool Function() isReaderRoute;

  final VoidCallback onBack;
  final VoidCallback onForward;

  /// Minimum horizontal pan before the gesture is a navigation candidate.
  final double distance;

  /// Pinch tolerance; any update beyond it cancels the gesture.
  final double scaleTolerance;

  @override
  State<TrackpadSwipeDetector> createState() => _TrackpadSwipeDetectorState();
}

enum _IndicatorSide { left, right }

class _TrackpadSwipeDetectorState extends State<TrackpadSwipeDetector> {
  static const _indicatorHold = Duration(milliseconds: 140);
  static const _indicatorFade = Duration(milliseconds: 180);

  Offset _pan = Offset.zero;
  bool _tracking = false;
  bool _cancelled = false;
  bool _fired = false;

  /// Which side the indicator sits on; null hides it entirely.
  _IndicatorSide? _indicatorSide;

  /// 0..1, derived from `|dx| / distance`.
  double _indicatorProgress = 0;

  /// Target opacity of the fade animation: true while shown, false while
  /// fading out.
  bool _indicatorShown = false;
  Timer? _indicatorRemoval;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerPanZoomStart: _start,
      onPointerPanZoomUpdate: _update,
      onPointerPanZoomEnd: _end,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          if (_indicatorSide != null) _buildIndicator(colors),
        ],
      ),
    );
  }

  Widget _buildIndicator(ColorScheme colors) {
    final size = 44 + 34 * _indicatorProgress;
    final onLeft = _indicatorSide == _IndicatorSide.left;
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: _indicatorShown ? 1 : 0,
          duration: _indicatorFade,
          curve: Curves.easeOut,
          child: Align(
            alignment: onLeft ? Alignment.centerLeft : Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Opacity(
                // Opacity grows with the swipe, reaching its strongest at the
                // navigation threshold.
                opacity: 0.35 + 0.65 * _indicatorProgress,
                child: Container(
                  key: TrackpadSwipeDetector.indicatorKey,
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.surface.withValues(alpha: 0.90),
                    border: Border.all(
                      color: colors.onSurface.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Icon(
                    onLeft ? Icons.arrow_back : Icons.arrow_forward,
                    color: colors.onSurface,
                    size: size * 0.48,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _start(PointerPanZoomStartEvent event) {
    _tracking = widget.enabled() && !widget.isReaderRoute();
    _cancelled = !_tracking;
    _fired = false;
    _pan = Offset.zero;
    _hideIndicator();
  }

  void _update(PointerPanZoomUpdateEvent event) {
    if (widget.isReaderRoute()) {
      // The route may switch to the reader mid-gesture; drop the gesture and
      // make sure no indicator can appear over the reader.
      _tracking = false;
      _cancelled = true;
      _hideIndicator();
      return;
    }
    if (!_tracking || _cancelled) return;
    if ((event.scale - 1).abs() > widget.scaleTolerance) {
      _cancelled = true;
      // A pinch is not a navigation gesture: the indicator disappears at once.
      _hideIndicator();
      return;
    }
    _pan = event.pan;
    final dx = _pan.dx;
    final dy = _pan.dy;
    if (dx == 0 || dy.abs() >= dx.abs()) {
      // Vertical scrolling dominates: never a navigation swipe.
      _hideIndicator();
      return;
    }
    _showIndicator(
      side: dx > 0 ? _IndicatorSide.left : _IndicatorSide.right,
      progress: (dx.abs() / widget.distance).clamp(0.0, 1.0),
    );
  }

  void _end(PointerPanZoomEndEvent _) {
    if (_tracking && !_cancelled && !_fired) {
      _evaluate();
    }
    _reset();
  }

  void _evaluate() {
    if (!widget.enabled()) {
      _fadeOutIndicator();
      return;
    }
    final dx = _pan.dx;
    final dy = _pan.dy;
    if (dy.abs() >= dx.abs()) {
      // Vertical release: this gesture is a scroll, not a navigation swipe.
      _hideIndicator();
      return;
    }
    if (dx.abs() < widget.distance) {
      _fadeOutIndicator();
      return;
    }
    if (widget.isReaderRoute()) {
      _fadeOutIndicator();
      return;
    }
    _fired = true;
    // Keep the indicator at full strength for a beat, then fade it out.
    _showIndicator(
      side: dx > 0 ? _IndicatorSide.left : _IndicatorSide.right,
      progress: 1,
    );
    _scheduleRemoval(hold: _indicatorHold);
    if (dx > 0) {
      widget.onBack();
    } else {
      widget.onForward();
    }
  }

  void _showIndicator({
    required _IndicatorSide side,
    required double progress,
  }) {
    _indicatorRemoval?.cancel();
    final sideChanged = _indicatorSide != side;
    final progressChanged = _indicatorProgress != progress;
    if (sideChanged || progressChanged || !_indicatorShown) {
      setState(() {
        _indicatorSide = side;
        _indicatorProgress = progress;
        _indicatorShown = true;
      });
    }
  }

  void _fadeOutIndicator() {
    if (_indicatorSide == null) return;
    _scheduleRemoval(hold: Duration.zero);
  }

  /// Fades the indicator out after [hold] and drops it from the tree once the
  /// fade completes.
  void _scheduleRemoval({required Duration hold}) {
    _indicatorRemoval?.cancel();
    _indicatorRemoval = Timer(hold, () {
      if (!mounted || _indicatorSide == null) return;
      if (_indicatorShown) {
        setState(() => _indicatorShown = false);
      }
      _indicatorRemoval = Timer(_indicatorFade, () {
        if (!mounted) return;
        setState(() => _indicatorSide = null);
      });
    });
  }

  void _hideIndicator() {
    _indicatorRemoval?.cancel();
    _indicatorRemoval = null;
    if (_indicatorSide == null && !_indicatorShown) return;
    setState(() {
      _indicatorSide = null;
      _indicatorShown = false;
      _indicatorProgress = 0;
    });
  }

  void _reset() {
    _tracking = false;
    _cancelled = false;
    _fired = false;
    _pan = Offset.zero;
  }

  @override
  void dispose() {
    _indicatorRemoval?.cancel();
    super.dispose();
  }
}
