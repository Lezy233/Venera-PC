import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:venera_next/components/settings_save_state.dart';
import 'package:venera_next/design_system/breakpoints.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/workspace_tab_drag.dart';
import 'desktop_chrome.dart';
import 'desktop_top_bar.dart';
import 'desktop_traffic_lights.dart';
import 'bookshelf_preview.dart';
import 'floating_nav_scope.dart';

/// Keeps the navigator at a fixed position in the tree across width changes.
/// Compact overlay state never becomes the user's wide-window preference.
class BookshelfWorkspace extends StatefulWidget {
  const BookshelfWorkspace({
    super.key,
    required this.navigation,
    required this.child,
    this.showToolbar = true,
  });
  final Widget navigation;
  final Widget child;

  /// Standalone bookshelf tests and non-window hosts keep the legacy local
  /// toolbar. The desktop production shell renders these controls in the
  /// merged WindowFrame row instead.
  final bool showToolbar;

  /// Stable keys for the sidebar-to-capsule morph transition layer
  /// (`design-spec.md` §2.3, §4).
  static const morphPanelKey = ValueKey('sidebar-morph-panel');
  static const morphControlsKey = ValueKey('sidebar-morph-controls');
  static const morphToggleKey = ValueKey('sidebar-morph-toggle');
  static const morphBackKey = ValueKey('sidebar-morph-back');
  static const morphForwardKey = ValueKey('sidebar-morph-forward');
  static const morphRefreshKey = ValueKey('sidebar-morph-refresh');
  static const morphTrafficLightsKey = ValueKey('sidebar-morph-traffic-lights');

  /// Minimum open dwell applied to pointer-driven hides of a morph preview
  /// (pointer hysteresis on top of the entry debounce and exit grace period).
  static const Duration previewMinDwell = AppMotion.emphasized;

  @override
  State<BookshelfWorkspace> createState() => _BookshelfWorkspaceState();
}

class _BookshelfWorkspaceState extends SettingsSaveState<BookshelfWorkspace>
    with TickerProviderStateMixin {
  static const preferenceKey = 'bookshelfExpanded';
  late bool expanded;
  bool overlay = false;
  bool compact = false;
  DesktopChromeController? chrome;
  final overlayFocus = FocusScopeNode(debugLabel: 'bookshelf overlay');
  final toolbarToggleFocus = FocusNode(debugLabel: 'bookshelf toolbar toggle');
  FocusNode? returnFocus;
  late final VoidCallback toggle = _toggle;
  bool _toolbarToggleFocused = false;

  // Sidebar reveal: 0 = hidden, 1 = fully revealed. Drives the pinned sidebar
  // (content offset + panel slide) and the compact overlay (panel slide +
  // scrim fade) so the navigation form change is a transition rather than a
  // hard cut (`design-spec.md` §2.3, §7.1). Only toggle/shortcut actions
  // animate it: breakpoint or window-width changes snap, so a resize stays
  // under the pointer.
  late final AnimationController _sidebarReveal;
  double _sidebarRevealTarget = 0;
  bool _reduceMotion = false;
  bool _morphing = false;

  // Hover/focus preview: trigger claims are debounced into `_previewVisible`.
  // The pointer trigger is the window's left-edge hot zone; the delay keeps a
  // pointer sweeping past the edge from flashing the panel, and the same-length
  // grace period covers the gap between the edge and the panel. Both timers are
  // cancelled in `dispose`; every callback also re-checks `mounted` so a closed
  // preview can never call `setState`.
  Timer? _previewShowTimer;
  Timer? _previewHideTimer;

  // Hover preview morph uses its own reveal controller so preview open/close
  // shares the panel-to-capsule morph geometry without moving the workspace
  // content offset (`design-spec.md` §4). `_previewMinDwellTimer` enforces a
  // minimum open dwell for pointer-driven hides (hysteresis) on top of the
  // entry debounce and exit grace period above.
  late final AnimationController _previewReveal;
  double _previewRevealTarget = 0;
  bool _previewMorphing = false;
  Timer? _previewMinDwellTimer;
  bool _previewMinDwellActive = false;
  bool _previewHideQueued = false;
  bool _previewVisible = false;
  bool _pointerOnPreview = false;
  bool _previewPointerHeldAfterDrop = false;
  final GlobalKey _previewPanelKey = GlobalKey(
    debugLabel: 'bookshelf hover preview panel',
  );
  bool _focusInPreview = false;
  bool _previewSuppressed = false;
  bool _previewPointerClaim = false;
  FocusNode? _suppressedFocusNode;
  final DesktopTrafficLights _trafficLights = DesktopTrafficLights();

  @override
  void initState() {
    super.initState();
    expanded = appdata.implicitData[preferenceKey] != false;
    _sidebarRevealTarget = expanded ? 1 : 0;
    _sidebarReveal = AnimationController(
      vsync: this,
      duration: AppMotion.emphasized,
      value: _sidebarRevealTarget,
    );
    _sidebarReveal.addStatusListener(_handleSidebarRevealStatus);
    _previewReveal = AnimationController(
      vsync: this,
      duration: AppMotion.emphasized,
      value: 0,
    );
    _previewReveal.addStatusListener(_handlePreviewRevealStatus);
    toolbarToggleFocus.addListener(_syncToggleFocus);
    if (widget.showToolbar) {
      registerBookshelfPreviewTriggerFocus(this, toolbarToggleFocus);
    }
    registerBookshelfPreviewDismissRequest(_handleDismissPreviewRequest);
    bookshelfPreviewPointer.addListener(_syncPreviewFromTriggers);
    bookshelfPreviewFocus.addListener(_syncPreviewFromTriggers);
    workspaceTabDragActive.addListener(_handleTabDragActiveChanged);
    GestureBinding.instance.pointerRouter.addGlobalRoute(
      _handleGlobalPointerRoute,
    );
  }

  /// Target reveal for the current sidebar form: the pinned sidebar in a wide
  /// window, the overlay panel in a compact one.
  double get _sidebarTarget => (compact ? overlay : expanded) ? 1 : 0;

  /// Moves the reveal to [next]. [animate] is false for changes the user did
  /// not trigger on the sidebar itself (breakpoint flips, window resizes), so
  /// those snap instead of trailing the pointer.
  void _setSidebarTarget(double next, {bool animate = true}) {
    if (_reduceMotion) {
      _sidebarRevealTarget = next;
      // `value=` stops any in-flight animation synchronously, so a reveal
      // redirected under reduced motion never leaves a morph layer behind.
      _morphing = false;
      _sidebarReveal.value = next;
      return;
    }
    // A non-animated sync to the target already being animated toward must
    // not cut that toggle motion (`didChangeDependencies` uses animate: false).
    if (_sidebarRevealTarget == next) return;
    _sidebarRevealTarget = next;
    if (!animate) {
      _morphing = false;
      _sidebarReveal.value = next;
      return;
    }
    // `animateTo` starts from the current value, so toggling mid-morph
    // reverses smoothly without recreating the controller or jumping.
    _sidebarReveal.animateTo(
      next,
      duration: AppMotion.emphasized,
      curve: Curves.easeOutCubic,
    );
  }

  void _handleSidebarRevealStatus(AnimationStatus status) {
    final animating = _sidebarReveal.isAnimating;
    if (animating != _morphing) {
      _morphing = animating;
      if (mounted) setState(() {});
    }
    _syncTrafficLights();
  }

  void _handlePreviewRevealStatus(AnimationStatus status) {
    final animating = _previewReveal.isAnimating;
    if (animating != _previewMorphing) {
      _previewMorphing = animating;
      if (mounted) setState(() {});
    }
    _syncTrafficLights();
    // After an Escape close morph completes, focus returns to the surviving
    // capsule/overlay switch rather than the preview's unmounted switch.
    if (!animating &&
        _previewReveal.value == 0 &&
        _previewSuppressed &&
        mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_previewSuppressed) return;
        final returned = focusBookshelfPreviewTrigger();
        if (returned != null) _suppressedFocusNode = returned;
      });
    }
  }

  /// Drives the preview reveal morph toward open (`true`) or capsule (`false`).
  /// Reduced motion and non-morph forms snap straight to the endpoint so no
  /// preview morph layer (or duplicate four controls) is left mounted.
  void _setPreviewTarget(bool show) {
    final next = show ? 1.0 : 0.0;
    if (_reduceMotion || !_morphEnabled) {
      _previewRevealTarget = next;
      _previewReveal.value = next; // stops any in-flight animation
      _previewMorphing = false;
      _previewMinDwellActive = false;
      _previewHideQueued = false;
      _syncTrafficLights();
      return;
    }
    if (_previewRevealTarget == next &&
        (_previewReveal.isAnimating || _previewReveal.value == next)) {
      return;
    }
    _previewRevealTarget = next;
    _previewReveal.animateTo(
      next,
      duration: AppMotion.emphasized,
      curve: Curves.easeOutCubic,
    );
    _previewMorphing = _previewReveal.isAnimating;
    _syncTrafficLights();
  }

  void _syncToggleFocus() {
    final focused = toolbarToggleFocus.hasFocus;
    if (focused == _toolbarToggleFocused) return;
    _toolbarToggleFocused = focused;
    setBookshelfPreviewFocus(this, active: focused);
  }

  bool get _previewEligible =>
      !compact && !expanded && chrome?.readerActions?.immersive != true;

  /// macOS and Linux hide the independent title bar in side tab bar mode, so
  /// the header controls live at the top of whichever sidebar surface is
  /// actually visible (expanded, compact overlay or hover preview).
  bool get _showSidebarHeader =>
      (desktopShellIsMacOS || desktopShellIsLinux) &&
      chrome?.sideTabBar == true;

  bool get _showPreview =>
      _previewVisible &&
      !compact &&
      !expanded &&
      chrome?.readerActions?.immersive != true;

  /// Whether a hover preview session owns the leading surfaces right now:
  /// open logically, or still morphing open/closed so the capsule must not
  /// mount a second copy of the four controls alongside it.
  bool get _previewSessionActive =>
      _previewEligible &&
      (_previewVisible ||
          (_morphEnabled && (_previewMorphing || _previewReveal.value > 0)));

  /// Whether any sidebar surface (pinned, compact overlay or hover preview) is
  /// currently on screen and owns the folded header controls.
  bool get _sidebarSurfaceVisible {
    if (chrome?.readerActions?.immersive == true) return false;
    if (compact) return overlay;
    return expanded || _previewSessionActive;
  }

  /// Whether sidebar toggles morph between the full panel and the floating
  /// capsule. Only the side tab bar's sidebar surface owns those four
  /// controls in its header and capsule; other forms keep their existing
  /// slide/header layout.
  bool get _morphEnabled => _showSidebarHeader && !widget.showToolbar;

  /// Whether the floating nav capsule stands in for the folded sidebar header
  /// (`design-spec.md` §4, §7.1): only in the side tab bar form, never while
  /// any sidebar surface owns those controls, never during immersive reading,
  /// and only once the reveal has finished collapsing so the two button sets
  /// can never be on screen together. The standalone local toolbar already
  /// carries the controls and never uses this capsule.
  bool get _showFloatingNav =>
      _showSidebarHeader &&
      !widget.showToolbar &&
      !_sidebarSurfaceVisible &&
      chrome?.readerActions?.immersive != true &&
      _sidebarReveal.value == 0;

  /// Outside the side tab bar form (top tab bar) native traffic lights are
  /// visible at their default frames. In the side tab bar form the visible
  /// dots come from [DesktopSidebarHeader]; native buttons stay visible only
  /// as a near-zero-alpha hit layer while a sidebar surface is on screen, and
  /// are hidden for the folded capsule and immersive reading
  /// (`design-spec.md` §4, §7.1).
  ///
  /// During a side tab bar morph the native hit layer is disabled entirely
  /// (`visible: false, centers: null`) so no invisible hit target or default
  /// frame flashes while the dots fade.
  bool get _trafficLightsMorphing =>
      _morphEnabled &&
      ((_morphing && _sidebarReveal.value != _sidebarRevealTarget) ||
          (_previewMorphing && _previewReveal.value != _previewRevealTarget));

  bool get _trafficLightsVisible {
    if (chrome?.sideTabBar != true) return true;
    if (_trafficLightsMorphing) return false;
    return _sidebarSurfaceVisible;
  }

  List<Offset>? get _trafficLightsOverlay =>
      chrome?.sideTabBar == true &&
          !_trafficLightsMorphing &&
          _sidebarSurfaceVisible
      ? DesktopSidebarHeader.trafficLightCenters
      : null;

  void _syncTrafficLights() => _trafficLights.applyState(
    visible: _trafficLightsVisible,
    centers: _trafficLightsOverlay,
  );

  Widget _buildSidebarContent({bool morph = false}) {
    if (!_showSidebarHeader) return widget.navigation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // During morph the single `DesktopWorkspaceNavControls` lives in the
        // flying overlay, so the header's own button row is not built (no
        // duplicate buttons, focus or semantics). The same 36px slot keeps
        // `widget.navigation` at its exact steady offset.
        if (morph)
          const SizedBox(height: AppSizes.titleBarHeight)
        else
          const DesktopSidebarHeader(),
        Expanded(child: widget.navigation),
      ],
    );
  }

  bool get _triggerClaimsActive =>
      bookshelfPreviewPointer.value || bookshelfPreviewFocus.value;

  void _cancelPreviewTimers() {
    _previewShowTimer?.cancel();
    _previewShowTimer = null;
    _previewHideTimer?.cancel();
    _previewHideTimer = null;
  }

  /// Drops the visible flag and the pointer/focus region state without
  /// scheduling a rebuild (callers either rebuild anyway or are already in
  /// `setState`). Does not stop an in-flight preview close morph; callers that
  /// switch away from preview altogether use [_snapPreviewClosed].
  void _resetPreviewState() {
    _cancelPreviewTimers();
    _previewMinDwellTimer?.cancel();
    _previewMinDwellTimer = null;
    _previewMinDwellActive = false;
    _previewHideQueued = false;
    _pointerOnPreview = false;
    _previewPointerHeldAfterDrop = false;
    _focusInPreview = false;
    _previewVisible = false;
  }

  /// Immediately drops preview state and snaps the preview reveal to `0`
  /// (pinning the sidebar or losing preview eligibility never runs a preview
  /// close morph alongside another surface that mounts `widget.navigation`).
  void _snapPreviewClosed() {
    _resetPreviewState();
    _previewRevealTarget = 0;
    _previewReveal.value = 0; // stops any in-flight preview animation
    _previewMorphing = false;
    _syncTrafficLights();
  }

  void _startPreviewMinDwellTimer() {
    _previewMinDwellTimer?.cancel();
    _previewMinDwellTimer = Timer(BookshelfWorkspace.previewMinDwell, () {
      _previewMinDwellTimer = null;
      _previewMinDwellActive = false;
      if (!mounted || !_previewVisible || !_previewHideQueued) return;
      _previewHideQueued = false;
      if (workspaceTabDragActive.value ||
          _triggerClaimsActive ||
          _pointerOnPreview ||
          _focusInPreview) {
        return;
      }
      _hidePreviewNow();
    });
  }

  void _hidePreviewNow() {
    final wasActive = _previewSessionActive;
    _resetPreviewState();
    _setPreviewTarget(false);
    if (wasActive && mounted) setState(() {});
    if (mounted) _syncTrafficLights();
  }

  void _showPreviewNow() {
    _cancelPreviewTimers();
    if (!mounted || !_previewEligible) return;
    if (_previewVisible) return;
    // Starting from `_previewReveal.value` lets a fresh hover during a close
    // morph reverse smoothly back toward open instead of restarting. The
    // minimum open dwell matches one morph duration and applies to morph
    // previews only; non-morph previews keep the bare grace period.
    _previewMinDwellActive = _morphEnabled && !_reduceMotion;
    if (_previewMinDwellActive) _startPreviewMinDwellTimer();
    setState(() => _previewVisible = true);
    _setPreviewTarget(true);
    _syncTrafficLights();
  }

  /// Debounces trigger claims into the visible preview.
  ///
  /// Pointer entry waits [AppMotion.fast] so sweeping past the window edge does
  /// not flash the panel; focus entry is immediate because keyboard intent is
  /// explicit. Leaving every trigger starts the same-length grace period, which
  /// the panel's own `MouseRegion` cancels when the pointer arrives (`2.4`).
  void _syncPreviewFromTriggers() {
    if (!mounted) return;
    final pointerClaim = bookshelfPreviewPointer.value;
    if (pointerClaim && !_previewPointerClaim) {
      // A fresh hover after Escape reopens the panel; the suppression only
      // exists to stop the focus hand-back from instantly reopening it.
      _previewSuppressed = false;
      _suppressedFocusNode = null;
    }
    _previewPointerClaim = pointerClaim;
    if (!_previewEligible) {
      _hidePreviewNow();
      return;
    }
    if (_previewSuppressed) {
      // The suppression only lasts while focus still sits where Escape left
      // it; a deliberate focus move to another node (or a fresh hover, handled
      // above) ends it. A transient null focus during morph handoff never does.
      final focused = FocusManager.instance.primaryFocus;
      if (focused != null && !identical(focused, _suppressedFocusNode)) {
        _previewSuppressed = false;
        _suppressedFocusNode = null;
      } else {
        _previewShowTimer?.cancel();
        _previewShowTimer = null;
        return;
      }
    }
    if (bookshelfPreviewFocus.value) {
      _showPreviewNow();
      return;
    }
    if (pointerClaim) {
      _previewHideTimer?.cancel();
      _previewHideTimer = null;
      _previewHideQueued = false;
      if (_previewVisible || _previewShowTimer != null) return;
      _previewShowTimer = Timer(AppMotion.fast, () {
        _previewShowTimer = null;
        if (!mounted || !_previewEligible || _previewSuppressed) return;
        if (!_triggerClaimsActive) return;
        _showPreviewNow();
      });
      return;
    }
    _previewShowTimer?.cancel();
    _previewShowTimer = null;
    if (_pointerOnPreview || _focusInPreview) return;
    _schedulePreviewHide();
  }

  void _schedulePreviewHide() {
    if (workspaceTabDragActive.value) return;
    if (!_previewVisible || _previewHideTimer != null) return;
    _previewHideTimer = Timer(AppMotion.fast, () {
      _previewHideTimer = null;
      if (!mounted) return;
      if (workspaceTabDragActive.value) return;
      if (_triggerClaimsActive || _pointerOnPreview || _focusInPreview) return;
      if (_previewMinDwellActive) {
        // Hysteresis: minimum open dwell not reached yet. Keep the preview up
        // until the dwell timer completes; re-entering in the meantime cancels
        // this queued hide and avoids open/close flapping at the edge.
        _previewHideQueued = true;
        return;
      }
      _hidePreviewNow();
    });
  }

  /// Keeps the preview open for the whole tab drag (the pointer may leave the
  /// panel while reordering) and re-evaluates the existing grace-period rules
  /// once the drag ends.
  ///
  /// A held vertical drag releases only after its drop animation and
  /// `onReorder` complete, publishing the global drop position. If that point
  /// is inside the floating panel the preview stays (and follows the pointer's
  /// later movement so leaving still starts the grace period); otherwise the
  /// existing grace-period rules close it.
  void _handleTabDragActiveChanged() {
    if (!mounted) return;
    if (workspaceTabDragActive.value) {
      workspaceTabDragReleasePosition.value = null;
      _previewPointerHeldAfterDrop = false;
      _previewHideTimer?.cancel();
      _previewHideTimer = null;
      return;
    }
    final dropPosition = workspaceTabDragReleasePosition.value;
    workspaceTabDragReleasePosition.value = null;
    if (!_previewVisible) return;
    if (dropPosition != null) {
      final rect = _previewPanelRect();
      if (rect != null && rect.contains(dropPosition)) {
        _pointerOnPreview = true;
        _previewPointerHeldAfterDrop = true;
        _previewHideTimer?.cancel();
        _previewHideTimer = null;
        return;
      }
      _pointerOnPreview = false;
      _previewPointerHeldAfterDrop = false;
    }
    _syncPreviewFromTriggers();
  }

  Rect? _previewPanelRect() {
    final box = _previewPanelKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _handleGlobalPointerRoute(PointerEvent event) {
    if (event is PointerHoverEvent || event is PointerMoveEvent) {
      _handlePreviewPointerPosition(event.position);
    }
  }

  /// Re-evaluates a drop-held pointer from real hover/move events instead of
  /// relying on the preview's `MouseRegion` to deliver a synthetic enter after
  /// the drag proxy overlay is removed.
  void _handlePreviewPointerPosition(Offset position) {
    if (!_previewPointerHeldAfterDrop || !_previewVisible) return;
    final rect = _previewPanelRect();
    if (rect != null && rect.contains(position)) return;
    _previewPointerHeldAfterDrop = false;
    _pointerOnPreview = false;
    _syncPreviewFromTriggers();
  }

  /// Escape closes the preview and hands focus back to the switch.
  ///
  /// The suppression flag keeps the focus hand-back from reopening the panel
  /// immediately; it lasts while focus stays on the switch and is dropped on a
  /// deliberate focus move or a fresh hover (`2.5`).
  void _dismissPreview() {
    if (!_previewVisible) return;
    _previewSuppressed = true;
    _suppressedFocusNode = FocusManager.instance.primaryFocus;
    _hidePreviewNow();
    // During a close morph the preview's own switch is still mounted; focus
    // parks on the root scope (clear of the shrinking surface) and returns to
    // the capsule switch once morph completion mounts it (see
    // `_handlePreviewRevealStatus`). Non-morph and reduced-motion closes have
    // already removed the preview here and return focus synchronously.
    if (_previewSessionActive) {
      final rootScope = FocusManager.instance.rootScope;
      rootScope.requestFocus();
      _suppressedFocusNode = rootScope;
    } else {
      final returned = focusBookshelfPreviewTrigger();
      if (returned != null) _suppressedFocusNode = returned;
    }
  }

  bool _handleDismissPreviewRequest() {
    if (!_previewVisible) return false;
    _dismissPreview();
    return true;
  }

  void _handleEdgeHotZoneEnter(PointerEnterEvent event) {
    if (!_previewEligible) return;
    setBookshelfPreviewPointer(this, active: true);
  }

  void _handleEdgeHotZoneExit(PointerExitEvent event) {
    setBookshelfPreviewPointer(this, active: false);
  }

  void _handlePreviewPointerEnter() {
    _pointerOnPreview = true;
    _previewHideTimer?.cancel();
    _previewHideTimer = null;
    _previewHideQueued = false;
    if (!_previewVisible && _previewSessionActive && !_previewSuppressed) {
      // Pointer came back into a preview that was morphing closed: reverse
      // open from the current reveal progress instead of closing under it.
      _showPreviewNow();
    }
  }

  void _handlePreviewPointerExit() {
    _pointerOnPreview = false;
    _previewPointerHeldAfterDrop = false;
    _syncPreviewFromTriggers();
  }

  void _handlePreviewFocusChange(bool focused) {
    _focusInPreview = focused;
    if (focused) {
      _previewHideTimer?.cancel();
      _previewHideTimer = null;
      _previewHideQueued = false;
      if (!_previewVisible && _previewSessionActive && !_previewSuppressed) {
        _showPreviewNow();
      }
      return;
    }
    _syncPreviewFromTriggers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    final nextCompact = Breakpoints.isCompact(context);
    if (compact != nextCompact) {
      overlay = false;
      if (overlayFocus.hasFocus) returnFocus?.requestFocus();
    }
    compact = nextCompact;
    // Breakpoint and preference-driven changes snap; only `_toggle` and
    // `_closeOverlay` animate the sidebar, and they update the target
    // themselves so a dependency change cannot restart or cut their motion.
    _setSidebarTarget(_sidebarTarget, animate: false);
    final next = DesktopChromeScope.maybeOf(context);
    if (chrome != next) {
      chrome?.setBookshelf();
      chrome = next;
    }
    // Compact, expanded and immersive all own their own branches (`2.7`); the
    // preview must never linger into them, and a pending debounce timer must
    // not resurrect it afterwards. Drop the edge hot-zone claim too so it
    // cannot reopen the preview after the pointer leaves and returns.
    if (!_previewEligible) {
      _snapPreviewClosed();
      setBookshelfPreviewPointer(this, active: false);
    }
    _scheduleSync();
  }

  void _scheduleSync() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) {
      chrome?.setBookshelf(
        toggle: toggle,
        expanded: compact ? overlay : expanded,
      );
      _syncTrafficLights();
    }
  });

  void _closeOverlay() {
    if (!overlay) return;
    setState(() => overlay = false);
    _setSidebarTarget(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && returnFocus?.context != null) returnFocus?.requestFocus();
    });
    _scheduleSync();
  }

  void _toggle() {
    if (!acceptsSettingsChanges) return;
    if (compact) {
      if (overlay) {
        _closeOverlay();
        return;
      }
      returnFocus = FocusManager.instance.primaryFocus;
      setState(() => overlay = true);
      _setSidebarTarget(1);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && overlay) overlayFocus.requestFocus();
      });
    } else {
      setState(() {
        expanded = !expanded;
        // Clicking the switch still toggles the pinned sidebar (`2.7`); an open
        // preview would otherwise cover the now-fixed sidebar.
        if (expanded) _snapPreviewClosed();
      });
      _setSidebarTarget(expanded ? 1 : 0);
      if (expanded) setBookshelfPreviewPointer(this, active: false);
      final value = expanded;
      final path = App.dataPath;
      unawaited(
        saveSetting(
          preferenceKey,
          () {
            if (App.dataPath != path) {
              throw StateError('Settings directory changed'.tl);
            }
            return appdata.updateImplicit(
              (draft) => draft[preferenceKey] = value,
            );
          },
          showSavedFeedback: false,
          isCurrent: () => App.dataPath == path,
        ),
      );
    }
    _scheduleSync();
  }

  @override
  void dispose() {
    _cancelPreviewTimers();
    _previewMinDwellTimer?.cancel();
    _sidebarReveal.removeStatusListener(_handleSidebarRevealStatus);
    _sidebarReveal.dispose();
    _previewReveal.removeStatusListener(_handlePreviewRevealStatus);
    _previewReveal.dispose();
    registerBookshelfPreviewDismissRequest(null);
    toolbarToggleFocus.removeListener(_syncToggleFocus);
    bookshelfPreviewPointer.removeListener(_syncPreviewFromTriggers);
    bookshelfPreviewFocus.removeListener(_syncPreviewFromTriggers);
    workspaceTabDragActive.removeListener(_handleTabDragActiveChanged);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(
      _handleGlobalPointerRoute,
    );
    clearBookshelfPreviewClaims(this);
    toolbarToggleFocus.dispose();
    chrome?.setBookshelf();
    overlayFocus.dispose();
    // Never leave the window without its native traffic lights or with a
    // stale invisible overlay after unmount; non-macOS ignores the bridge.
    _trafficLights.applyState(visible: true, centers: null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    overlayFocus.traversalEdgeBehavior = compact
        ? TraversalEdgeBehavior.closedLoop
        : TraversalEdgeBehavior.parentScope;
    // The workspace root paints a continuous content background. The floating
    // sidebar panel is inset by [AppSpacing.sm] on all four sides, so without
    // it the gap around the panel shows whatever sits behind the app — on
    // Linux a transparent window surface, i.e. a near-black ring in the dark
    // theme. See `design-spec.md` §4 设计一致性不变式 ②.
    return ColoredBox(
      key: const ValueKey('bookshelf-workspace-background'),
      color: Theme.of(context).colorScheme.contentSurface,
      child: Focus(
        canRequestFocus: false,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            if (compact && overlay) {
              _closeOverlay();
              return KeyEventResult.handled;
            }
            // Escape belongs to the preview only while it is visible; other
            // global Escape semantics (dialogs, overlays) never reach this node
            // because their focus lives above this subtree.
            if (_previewVisible) {
              _dismissPreview();
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
        child: withSettingsSaveFailureFeedback(
          AnimatedBuilder(
            animation: Listenable.merge([_sidebarReveal, _previewReveal]),
            builder: (context, _) => _buildLayers(context),
          ),
        ),
      ),
    );
  }

  /// The floating sidebar surface shared by the pinned sidebar, the compact
  /// overlay and the hover preview (`design-spec.md` §1, §4, §7.1): an inset
  /// rounded card instead of a full-height edge panel. Every tab bar form
  /// keeps the same [AppSpacing.sm] inset on all four sides; the macOS side
  /// tab bar's self-drawn traffic lights inside the header sit 12px from the
  /// panel's top and leading edges.
  Widget _sidebarPanel(
    BuildContext context, {
    required bool floating,
    required Widget child,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: DecoratedBox(
        key: const ValueKey('bookshelf-sidebar-panel'),
        decoration: appSurface(
          color: scheme.contentSurfaceRaised,
          radius: AppRadius.lg,
          side: BorderSide(color: scheme.shellBorder, width: AppSizes.hairline),
          shadows: floating ? AppShadows.floating(scheme) : null,
        ),
        child: appClipRRect(
          radius: AppRadius.lg,
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
    );
  }

  /// Morph transition layer between the full sidebar surface and the folded
  /// capsule (`design-spec.md` §2.3, §4). [reveal] is the eased
  /// `_sidebarReveal` value (0 = capsule, 1 = full panel).
  ///
  /// The surface rect, superellipse radius, fill and shadow interpolate from
  /// the `sm`-inset panel surface (`width - 2*sm` × `height - 2*sm`,
  /// `AppRadius.lg`, `contentSurfaceRaised`) to the capsule surface
  /// (`floatingNavWidth` × `floatingNavHeight`, `AppRadius.pill`,
  /// `contentSurfaceHigh`). Full sidebar content stays inside the clip at
  /// its un-morphed full size (no reflow), fading out over the first 35% of
  /// collapse and back in over the last 35% of expansion, with pointer,
  /// focus and semantics disabled. A single `DesktopWorkspaceNavControls`
  /// row flies from the expanded header slot to the capsule padding, with
  /// its vertical center fixed at 26 in workspace coordinates.
  ///
  /// On macOS the self-drawn traffic lights stay anchored at their header
  /// centers (never flying into the capsule) and fade with
  /// `Interval(0.7, 1.0)` on [reveal]: out over the first 30% of collapse and
  /// back in over the last 30% of expansion, with hit testing, focus and
  /// semantics disabled for the whole morph. [forPreview] selects the preview
  /// focus wrapper instead of the overlay focus scope.
  Widget _buildMorphLayer(
    BuildContext context, {
    required double sidebarWidth,
    required double reveal,
    bool forPreview = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final chrome = this.chrome;
    // Expanded header control leading matches `DesktopSidebarHeader` (80 on
    // macOS after the dots, AppSpacing.sm on Linux which has no dots), so
    // handoff at reveal = 1 is pixel-identical. Collapsed leading matches the
    // capsule's `AppSpacing.xs` horizontal padding (window x = 8 + 4 = 12).
    final expandedLeading = desktopShellIsMacOS
        ? DesktopSidebarHeader.macOSNavControlsLeading
        : AppSpacing.sm;
    final controlsLeading = lerpDouble(AppSpacing.xs, expandedLeading, reveal)!;
    final contentOpacity = const Interval(0.65, 1.0).transform(reveal);
    final trafficLightsOpacity = const Interval(0.7, 1.0).transform(reveal);
    // Interpolate the capsule's *clamped* radius (half height = 18), never
    // `AppRadius.pill` (999): a lerp from 999 to 12 produced huge intermediate
    // radii that looked like a central ellipse and curved over the buttons.
    final capsuleRadius = AppSizes.floatingNavHeight / 2;
    final radius = lerpDouble(capsuleRadius, AppRadius.lg, reveal)!;

    final surface = LayoutBuilder(
      builder: (context, constraints) {
        final fullSurfaceWidth = sidebarWidth - AppSpacing.sm * 2;
        final fullSurfaceHeight = constraints.maxHeight - AppSpacing.sm * 2;
        final rect = Rect.fromLTWH(
          AppSpacing.sm,
          AppSpacing.sm,
          lerpDouble(AppSizes.floatingNavWidth, fullSurfaceWidth, reveal)!,
          lerpDouble(AppSizes.floatingNavHeight, fullSurfaceHeight, reveal)!,
        );
        return Stack(
          children: [
            // The floating frame always grows out of the exact folded capsule
            // rect (top-left anchored at (8, 8)); only content and its clip are
            // inside the surface decoration.
            Positioned.fromRect(
              rect: rect,
              child: DecoratedBox(
                key: BookshelfWorkspace.morphPanelKey,
                decoration: appSurface(
                  color: Color.lerp(
                    scheme.contentSurfaceHigh,
                    scheme.contentSurfaceRaised,
                    reveal,
                  ),
                  radius: radius,
                  side: BorderSide(
                    color: scheme.shellBorder,
                    width: AppSizes.hairline,
                  ),
                  shadows: AppShadows.floating(scheme),
                ),
                child: appClipRRect(
                  radius: radius,
                  child: Material(
                    type: MaterialType.transparency,
                    child: OverflowBox(
                      alignment: Alignment.topLeft,
                      minWidth: fullSurfaceWidth,
                      maxWidth: fullSurfaceWidth,
                      minHeight: fullSurfaceHeight,
                      maxHeight: fullSurfaceHeight,
                      child: IgnorePointer(
                        ignoring: true,
                        child: ExcludeFocus(
                          excluding: true,
                          child: ExcludeSemantics(
                            excluding: true,
                            child: Opacity(
                              opacity: contentOpacity,
                              child: _buildSidebarContent(morph: true),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Traffic dots and the four navigation controls are painted OUTSIDE
            // the panel's superellipse clip so the expanding corner never
            // covers or slices any button on intermediate frames.
            if (desktopShellIsMacOS)
              Positioned(
                left: rect.left + AppSizes.trafficLightLeadingInset,
                top: rect.top,
                width: DesktopSidebarTrafficLights.width,
                height: AppSizes.floatingNavHeight,
                child: IgnorePointer(
                  ignoring: true,
                  child: ExcludeFocus(
                    excluding: true,
                    child: ExcludeSemantics(
                      excluding: true,
                      child: Center(
                        child: Opacity(
                          key: BookshelfWorkspace.morphTrafficLightsKey,
                          opacity: trafficLightsOpacity,
                          child: const DesktopSidebarTrafficLights(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: rect.left + controlsLeading,
              top: rect.top,
              width: AppSizes.navControlWidth * 4,
              height: AppSizes.floatingNavHeight,
              child: DesktopWorkspaceNavControls(
                key: BookshelfWorkspace.morphControlsKey,
                toggleKey: BookshelfWorkspace.morphToggleKey,
                backKey: BookshelfWorkspace.morphBackKey,
                forwardKey: BookshelfWorkspace.morphForwardKey,
                refreshKey: BookshelfWorkspace.morphRefreshKey,
                onRefresh: chrome?.refresh,
                refreshEnabled: chrome?.canRefresh ?? false,
              ),
            ),
          ],
        );
      },
    );

    return Positioned.fill(
      child: forPreview
          ? FocusTraversalGroup(
              policy: ReadingOrderTraversalPolicy(),
              child: surface,
            )
          : FocusScope(
              node: overlayFocus,
              onKeyEvent: (_, event) {
                if (compact &&
                    overlay &&
                    event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.escape) {
                  _closeOverlay();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: surface,
            ),
    );
  }

  /// Builds the shell layers for the current sidebar reveal value.
  ///
  /// Re-runs on every reveal tick so the sidebar panel and the workspace offset
  /// move together (`design-spec.md` §2.3, §7.1). `widget.child` and
  /// `widget.navigation` stay the same instances, so neither payload subtree
  /// rebuilds during the transition.
  Widget _buildLayers(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final forward = chrome?.workspaceActions?.forward;
    final immersive = chrome?.readerActions?.immersive == true;
    final scale =
        MediaQuery.textScalerOf(context).scale(AppFontSize.body) /
        AppFontSize.body;
    final width = math.min(
      AppSizes.bookshelfWidth,
      MediaQuery.sizeOf(context).width - AppSizes.navItemSize,
    );
    // 0 hidden .. 1 revealed, already eased by the controller's simulation.
    final reveal = _sidebarReveal.value;
    // While the reveal controller animates in the side tab bar form, one morph
    // layer owns the surface and the four controls; on completion `_morphing`
    // clears and the exact matching steady sidebar or capsule takes over.
    final showMorph =
        _morphEnabled &&
        _morphing &&
        !immersive &&
        reveal != _sidebarRevealTarget;
    // The sidebar panel stays mounted while the non-morph collapse animation
    // runs so it slides out together with the workspace offset instead of
    // disappearing on the first frame.
    final sidebarMounted =
        !showMorph &&
        !immersive &&
        ((!compact && expanded) || (compact && overlay) || reveal > 0);
    // Hover/focus preview for the collapsed bookshelf. Mutually exclusive with
    // the fixed sidebar (expanded), the compact overlay (compact) and a panel
    // that is still sliding out, so `widget.navigation` is never mounted twice.
    // `_previewVisible` already follows those forms, the extra conditions are a
    // guard (`2.7`).
    // Hover preview in the side tab bar form runs the same panel-to-capsule
    // morph on `_previewReveal` (never moving the content offset) and only
    // hands off to the steady preview panel or folded capsule at an endpoint.
    final showPreviewMorph =
        _morphEnabled &&
        !immersive &&
        _previewSessionActive &&
        _previewMorphing;
    final showPreview =
        _showPreview && reveal == 0 && !showMorph && !showPreviewMorph;
    // The floating nav capsule overlays the content's top-left corner and
    // shares its row with the page header: the content keeps its full height
    // and the header itself yields the capsule's width
    // (`design-spec.md` §4, §7.1). During preview morph the preview's session
    // suppresses the capsule so four controls never duplicate.
    final showFloatingNav = _showFloatingNav && !showMorph && !showPreviewMorph;
    // Capsule appearance progress for `FloatingNavScope`: 1 at the steady
    // folded capsule, 0 when expanded or once the preview fully replaces the
    // capsule, and continuous in between for both sidebar and preview morph.
    final capsuleProgress = !_morphEnabled || immersive
        ? (showFloatingNav ? 1.0 : 0.0)
        : _previewSessionActive
        ? 1 - _previewReveal.value
        : 1 - reveal;
    // Keep the native hit layer state on the exact frame its dots mount or
    // unmount (deduplicated inside `applyState`, so steady frames are silent).
    _syncTrafficLights();
    return Stack(
      children: [
        Positioned.fill(
          // The pinned sidebar inset follows the reveal, so the workspace
          // slides instead of jumping when the sidebar opens or closes.
          left: !immersive && !compact ? width * reveal : 0,
          child: ExcludeFocus(
            excluding: compact && overlay,
            child: Column(
              children: [
                Visibility(
                  visible: widget.showToolbar && !immersive,
                  maintainState: true,
                  child: Material(
                    color: scheme.shellSurface,
                    child: Container(
                      key: const ValueKey('workspace-toolbar'),
                      constraints: BoxConstraints(
                        minHeight: AppSizes.workspaceToolbarHeight * scale,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: scheme.shellBorder,
                            width: AppSizes.hairline,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Semantics(
                            toggled: compact ? overlay : expanded,
                            child: IconButton(
                              focusNode: toolbarToggleFocus,
                              tooltip: 'Toggle bookshelf'.tl,
                              onPressed: _toggle,
                              icon: const Icon(Icons.view_sidebar_outlined),
                            ),
                          ),
                          if (chrome != null) ...[
                            IconButton(
                              tooltip: 'Back'.tl,
                              onPressed: chrome!.canGoBack
                                  ? chrome!.goBack
                                  : null,
                              icon: Icon(
                                Icons.arrow_back,
                                color: chrome!.canGoBack
                                    ? null
                                    : scheme.disabledForeground,
                              ),
                            ),
                            // Forward stays mounted while unavailable so
                            // the toolbar keeps a stable layout (2.4).
                            IconButton(
                              tooltip: 'Go forward'.tl,
                              onPressed: chrome!.canForward && forward != null
                                  ? forward
                                  : null,
                              icon: Icon(
                                Icons.arrow_forward,
                                color: chrome!.canForward
                                    ? null
                                    : scheme.disabledForeground,
                              ),
                            ),
                          ],
                          const Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: DesktopSearchBox(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  // `widget.child` stays the same instance, so the page
                  // subtree is never rebuilt by the reveal; only headers that
                  // read the capsule signal rebuild when it flips.
                  child: FloatingNavScope(
                    visible: showFloatingNav,
                    capsuleProgress: capsuleProgress,
                    child: widget.child,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!immersive && compact && (overlay || reveal > 0))
          Positioned.fill(
            child: ModalBarrier(
              key: const ValueKey('bookshelf-scrim'),
              dismissible: true,
              onDismiss: _closeOverlay,
              color: scheme.scrim.withValues(
                alpha: AppOpacity.selectedContainer * reveal,
              ),
              semanticsLabel: 'Close bookshelf'.tl,
            ),
          ),
        if (sidebarMounted)
          Positioned(
            // Slides in from the leading edge in step with the workspace
            // offset, so the panel's trailing edge stays glued to it. The
            // panel itself is drawn inset inside this column.
            left: -width * (1 - reveal),
            top: 0,
            bottom: 0,
            width: width,
            child: FocusScope(
              node: overlayFocus,
              onKeyEvent: (_, event) {
                if (compact &&
                    overlay &&
                    event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.escape) {
                  _closeOverlay();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: _sidebarPanel(
                context,
                floating: compact,
                child: _buildSidebarContent(),
              ),
            ),
          ),
        if (showPreview)
          // Floating preview: overlays the content without shifting it and
          // deliberately has no ModalBarrier (the pointer leaving the
          // trigger closes it). FocusTraversalGroup stays inside the
          // Positioned and outside the panel so Tab order covers the
          // preview's Search entry and navigation items.
          //
          // The panel keeps the preview alive while the pointer or focus
          // is inside it. Clicks and the rebuilds they trigger never close
          // it; only leaving the panel (after the grace period), Escape or
          // losing preview eligibility does.
          Positioned(
            key: const ValueKey('bookshelf-hover-preview'),
            left: 0,
            top: 0,
            bottom: 0,
            width: width,
            child: MouseRegion(
              key: _previewPanelKey,
              onEnter: (_) => _handlePreviewPointerEnter(),
              onExit: (_) => _handlePreviewPointerExit(),
              child: Focus(
                canRequestFocus: false,
                onFocusChange: _handlePreviewFocusChange,
                child: FocusTraversalGroup(
                  policy: ReadingOrderTraversalPolicy(),
                  child: _sidebarPanel(
                    context,
                    floating: true,
                    child: _buildSidebarContent(),
                  ),
                ),
              ),
            ),
          ),
        if (showPreviewMorph)
          // Preview morph keeps the `bookshelf-hover-preview` anchor and the
          // full preview footprint's translucent MouseRegion so pointer entry
          // keeps the preview alive across the whole animation (and before the
          // growing surface reaches the pointer). Clicks outside the flying
          // controls still fall through to the page below during morph.
          Positioned(
            key: const ValueKey('bookshelf-hover-preview'),
            left: 0,
            top: 0,
            bottom: 0,
            width: width,
            child: MouseRegion(
              key: _previewPanelKey,
              hitTestBehavior: HitTestBehavior.translucent,
              onEnter: (_) => _handlePreviewPointerEnter(),
              onExit: (_) => _handlePreviewPointerExit(),
              child: Focus(
                canRequestFocus: false,
                onFocusChange: _handlePreviewFocusChange,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildMorphLayer(
                      context,
                      sidebarWidth: width,
                      reveal: _previewReveal.value,
                      forPreview: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        // Folded side tab bar: the sidebar switch and history controls stay
        // reachable in the content's top-left corner, inset from the edge
        // (`design-spec.md` §4, §7.1). The capsule does not follow the reveal
        // offset — while it is up the reveal is 0 and the content starts at
        // the leading edge.
        if (showFloatingNav)
          const Positioned(
            left: AppSpacing.sm,
            top: AppSpacing.sm,
            child: DesktopFloatingNavCluster(),
          ),
        if (showMorph)
          _buildMorphLayer(context, sidebarWidth: width, reveal: reveal),
        // The left-edge hover strip only observes the pointer: translucent
        // hit testing keeps clicks and scrolling on the content below.
        Positioned(
          key: const ValueKey('bookshelf-edge-hot-zone'),
          left: 0,
          top: 0,
          bottom: 0,
          width: AppSizes.sidebarEdgeHotZoneWidth,
          child: MouseRegion(
            hitTestBehavior: HitTestBehavior.translucent,
            onEnter: _handleEdgeHotZoneEnter,
            onExit: _handleEdgeHotZoneExit,
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }
}
