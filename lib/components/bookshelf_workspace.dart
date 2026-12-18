import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:venera_next/components/settings_save_state.dart';
import 'package:venera_next/design_system/breakpoints.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/workspace_tab_drag.dart';
import 'desktop_chrome.dart';
import 'desktop_top_bar.dart';
import 'desktop_traffic_lights.dart';
import 'bookshelf_preview.dart';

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
  @override
  State<BookshelfWorkspace> createState() => _BookshelfWorkspaceState();
}

class _BookshelfWorkspaceState extends SettingsSaveState<BookshelfWorkspace> {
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

  // Hover/focus preview: trigger claims are debounced into `_previewVisible`.
  // The pointer trigger is the window's left-edge hot zone; the delay keeps a
  // pointer sweeping past the edge from flashing the panel, and the same-length
  // grace period covers the gap between the edge and the panel. Both timers are
  // cancelled in `dispose`; every callback also re-checks `mounted` so a closed
  // preview can never call `setState`.
  Timer? _previewShowTimer;
  Timer? _previewHideTimer;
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

  /// Whether any sidebar surface (pinned, compact overlay or hover preview) is
  /// currently on screen and owns the folded header controls.
  bool get _sidebarSurfaceVisible {
    if (chrome?.readerActions?.immersive == true) return false;
    if (compact) return overlay;
    return expanded || _showPreview;
  }

  bool get _trafficLightsVisible =>
      chrome?.sideTabBar != true || _sidebarSurfaceVisible;

  void _syncTrafficLights() => _trafficLights.sync(_trafficLightsVisible);

  Widget _buildSidebarContent() {
    if (!_showSidebarHeader) return widget.navigation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
  /// `setState`).
  void _resetPreviewState() {
    _cancelPreviewTimers();
    _pointerOnPreview = false;
    _previewPointerHeldAfterDrop = false;
    _focusInPreview = false;
    _previewVisible = false;
  }

  void _hidePreviewNow() {
    final wasVisible = _previewVisible;
    _resetPreviewState();
    if (wasVisible && mounted) setState(() {});
    if (mounted) _syncTrafficLights();
  }

  void _showPreviewNow() {
    _cancelPreviewTimers();
    if (_previewVisible || !mounted || !_previewEligible) return;
    setState(() => _previewVisible = true);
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
      // it; a deliberate focus move (or a fresh hover, handled above) ends it.
      final focused = FocusManager.instance.primaryFocus;
      if (focused == null || !identical(focused, _suppressedFocusNode)) {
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
    final returned = focusBookshelfPreviewTrigger();
    if (returned != null) _suppressedFocusNode = returned;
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
      return;
    }
    _syncPreviewFromTriggers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextCompact = Breakpoints.isCompact(context);
    if (compact != nextCompact) {
      overlay = false;
      if (overlayFocus.hasFocus) returnFocus?.requestFocus();
    }
    compact = nextCompact;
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
      _resetPreviewState();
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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && overlay) overlayFocus.requestFocus();
      });
    } else {
      setState(() {
        expanded = !expanded;
        // Clicking the switch still toggles the pinned sidebar (`2.7`); an open
        // preview would otherwise cover the now-fixed sidebar.
        if (expanded) _resetPreviewState();
      });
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
    // Never leave the window without its native traffic lights after the
    // sidebar surface unmounts; the bridge ignores non-macOS platforms.
    _trafficLights.sync(true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    overlayFocus.traversalEdgeBehavior = compact
        ? TraversalEdgeBehavior.closedLoop
        : TraversalEdgeBehavior.parentScope;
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
    // Hover/focus preview for the collapsed bookshelf. Mutually exclusive with
    // the fixed sidebar (expanded) and the compact overlay (compact), so
    // `widget.navigation` is never mounted twice. `_previewVisible` already
    // follows those forms, the extra conditions are a guard (`2.7`).
    final showPreview = _showPreview;
    return Focus(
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
        Stack(
          children: [
            Positioned.fill(
              left: !immersive && !compact && expanded ? width : 0,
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
                                  onPressed:
                                      chrome!.canForward && forward != null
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
                              if (chrome?.favoritesActive == true)
                                const DesktopLayoutControls(),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: widget.child),
                  ],
                ),
              ),
            ),
            if (!immersive && compact && overlay)
              Positioned.fill(
                child: ModalBarrier(
                  key: const ValueKey('bookshelf-scrim'),
                  dismissible: true,
                  onDismiss: _closeOverlay,
                  color: scheme.scrim.withValues(
                    alpha: AppOpacity.selectedContainer,
                  ),
                  semanticsLabel: 'Close bookshelf'.tl,
                ),
              ),
            if (!immersive && ((!compact && expanded) || (compact && overlay)))
              Positioned(
                left: 0,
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
                  child: Material(
                    color: scheme.shellSurface,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          right: BorderSide(
                            color: scheme.shellBorder,
                            width: AppSizes.hairline,
                          ),
                        ),
                      ),
                      child: _buildSidebarContent(),
                    ),
                  ),
                ),
              ),
            if (showPreview)
              // Floating preview: overlays the content without shifting it and
              // deliberately has no ModalBarrier (the pointer leaving the
              // trigger closes it). FocusTraversalGroup stays inside the
              // Positioned and outside the Material so Tab order covers the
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
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          boxShadow: AppShadows.floating(scheme),
                        ),
                        child: Material(
                          color: scheme.shellSurface,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(
                                  color: scheme.shellBorder,
                                  width: AppSizes.hairline,
                                ),
                              ),
                            ),
                            child: _buildSidebarContent(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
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
        ),
      ),
    );
  }
}
