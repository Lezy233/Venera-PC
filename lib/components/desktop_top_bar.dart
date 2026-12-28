import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';
import 'package:venera_next/design_system/breakpoints.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/routing/app_navigation.dart';

import 'bookshelf_preview.dart';
import 'desktop_chrome.dart';
import 'desktop_traffic_lights.dart';
import 'floating_nav_scope.dart';

/// Geometry every sidebar switch / back / forward / refresh control shares:
/// one [AppSizes.navControlWidth] × [AppSizes.floatingNavHeight] hit target
/// with an [AppSizes.shellIconSize] icon on its center. The tap-target padding
/// is dropped so the four controls keep the same vertical center in both the
/// sidebar header and the folded capsule (`design-spec.md` §4, §7.1).
final ButtonStyle _navControlStyle = IconButton.styleFrom(
  padding: EdgeInsets.zero,
  fixedSize: const Size(AppSizes.navControlWidth, AppSizes.floatingNavHeight),
  iconSize: AppSizes.shellIconSize,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

class DesktopBookshelfToggle extends StatefulWidget {
  const DesktopBookshelfToggle({super.key});

  @override
  State<DesktopBookshelfToggle> createState() => _DesktopBookshelfToggleState();
}

class _DesktopBookshelfToggleState extends State<DesktopBookshelfToggle> {
  final FocusNode _focusNode = FocusNode(
    debugLabel: 'bookshelf top bar toggle',
  );
  bool _available = true;
  bool _focusActive = false;

  @override
  void initState() {
    super.initState();
    registerBookshelfPreviewTriggerFocus(this, _focusNode);
    _focusNode.addListener(_syncFocus);
  }

  void _syncFocus() {
    final active = _focusNode.hasFocus;
    if (active == _focusActive) return;
    _focusActive = active;
    setBookshelfPreviewFocus(this, active: active);
  }

  // `chrome.setBookshelf()` without arguments unregisters the toggle for a
  // frame, which drops focus without the focus node necessarily reporting it.
  // Release the claims after the frame so a stationary switch cannot strand
  // the preview open.
  void _releaseWhenStillUnavailable() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _available) return;
      clearBookshelfPreviewClaims(this);
    });
  }

  @override
  void dispose() {
    _focusNode.removeListener(_syncFocus);
    clearBookshelfPreviewClaims(this);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chrome = DesktopChromeScope.maybeOf(context);
    if (chrome?.bookshelfAvailable != true) {
      if (_available || _focusActive) {
        _available = false;
        _focusActive = false;
        _releaseWhenStillUnavailable();
      }
      return const SizedBox.shrink();
    }
    _available = true;
    return Focus(
      canRequestFocus: false,
      onKeyEvent: (_, event) {
        // Only consume Escape when a preview is actually open; every other
        // Escape semantic keeps working because the request reports false.
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape &&
            dismissBookshelfPreview()) {
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Semantics(
        toggled: chrome!.bookshelfExpanded,
        child: IconButton(
          focusNode: _focusNode,
          tooltip: 'Toggle bookshelf'.tl,
          style: _navControlStyle,
          iconSize: AppSizes.shellIconSize,
          icon: const Icon(
            Icons.view_sidebar_outlined,
            size: AppSizes.shellIconSize,
          ),
          onPressed: chrome.toggleBookshelf,
        ),
      ),
    );
  }
}

/// Sidebar switch, history controls and the page refresh control, shared by
/// the side tab bar's sidebar header and the floating nav capsule that stands
/// in for it while the sidebar surface is folded (`design-spec.md` §4, §7.1).
///
/// All four controls are [AppSizes.navControlWidth] ×
/// [AppSizes.floatingNavHeight] (40×36) hit targets with an
/// [AppSizes.shellIconSize] (18) icon on one vertical center. Back, forward
/// and refresh stay mounted while unavailable so the row keeps a stable layout
/// instead of letting the remaining buttons shift.
///
/// The refresh control is a placeholder until the workspace refresh channel
/// registers a handler for the active tab's topmost route: it stays disabled
/// unless the host passes both [onRefresh] and [refreshEnabled].
class DesktopWorkspaceNavControls extends StatelessWidget {
  const DesktopWorkspaceNavControls({
    super.key,
    this.toggleKey,
    this.backKey,
    this.forwardKey,
    this.refreshKey,
    this.onRefresh,
    this.refreshEnabled = false,
  });

  final Key? toggleKey;
  final Key? backKey;
  final Key? forwardKey;
  final Key? refreshKey;

  /// Reloads the active tab's topmost route. `null` keeps the refresh control
  /// disabled in its slot.
  final VoidCallback? onRefresh;

  /// Whether the active page accepts a refresh right now: a page without a
  /// registered handler, or a refresh already running, disables the control.
  final bool refreshEnabled;

  @override
  Widget build(BuildContext context) {
    final chrome = DesktopChromeScope.maybeOf(context);
    if (chrome == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final forward = chrome.workspaceActions?.forward;
    final refresh = onRefresh;
    final canRefresh = refreshEnabled && refresh != null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DesktopBookshelfToggle(key: toggleKey),
        IconButton(
          key: backKey,
          tooltip: 'Back'.tl,
          style: _navControlStyle,
          iconSize: AppSizes.shellIconSize,
          onPressed: chrome.canGoBack ? chrome.goBack : null,
          icon: Icon(
            Icons.arrow_back,
            size: AppSizes.shellIconSize,
            color: chrome.canGoBack ? null : scheme.disabledForeground,
          ),
        ),
        IconButton(
          key: forwardKey,
          tooltip: 'Go forward'.tl,
          style: _navControlStyle,
          iconSize: AppSizes.shellIconSize,
          onPressed: chrome.canForward && forward != null ? forward : null,
          icon: Icon(
            Icons.arrow_forward,
            size: AppSizes.shellIconSize,
            color: chrome.canForward ? null : scheme.disabledForeground,
          ),
        ),
        IconButton(
          key: refreshKey,
          tooltip: 'Refresh'.tl,
          style: _navControlStyle,
          iconSize: AppSizes.shellIconSize,
          onPressed: canRefresh ? refresh : null,
          icon: Icon(
            Icons.refresh,
            size: AppSizes.shellIconSize,
            color: canRefresh ? null : scheme.disabledForeground,
          ),
        ),
      ],
    );
  }
}

/// Floating nav capsule that keeps the sidebar switch, history controls and the
/// page refresh control in the content's top-left corner while the side tab bar
/// hides every sidebar surface (`design-spec.md` §4, §7.1).
///
/// A `contentSurfaceHigh` pill of exactly [AppSizes.floatingNavHeight] with a
/// 1px `shellBorder` and [AppShadows.floating]. It is an overlay: the
/// surrounding workspace MUST NOT reserve a band for it, and page headers
/// yield [AppSizes.floatingNavLeadingInset] on their leading side instead
/// (see `FloatingNavScope`). The blank area around the four controls drags the
/// window; the controls themselves keep priority.
class DesktopFloatingNavCluster extends StatelessWidget {
  const DesktopFloatingNavCluster({super.key});

  static const ValueKey<String> clusterKey = ValueKey('floating-nav-cluster');
  static const ValueKey<String> toggleKey = ValueKey('floating-nav-toggle');
  static const ValueKey<String> backKey = ValueKey('floating-nav-back');
  static const ValueKey<String> forwardKey = ValueKey('floating-nav-forward');
  static const ValueKey<String> refreshKey = ValueKey('floating-nav-refresh');

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chrome = DesktopChromeScope.maybeOf(context);
    return DecoratedBox(
      key: clusterKey,
      decoration: appSurface(
        color: scheme.contentSurfaceHigh,
        radius: AppRadius.pill,
        side: BorderSide(color: scheme.shellBorder, width: AppSizes.hairline),
        shadows: AppShadows.floating(scheme),
      ),
      child: SizedBox(
        width: AppSizes.floatingNavWidth,
        height: AppSizes.floatingNavHeight,
        child: Stack(
          children: [
            // Background layer: the capsule's own padding drags the window,
            // while the controls above are hit-tested first
            // (`design-spec.md` §4, §7.1).
            const Positioned.fill(
              child: DragToMoveArea(
                key: FloatingNavScope.capsuleDragAreaKey,
                child: SizedBox.expand(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: DesktopWorkspaceNavControls(
                toggleKey: toggleKey,
                backKey: backKey,
                forwardKey: forwardKey,
                refreshKey: refreshKey,
                onRefresh: chrome?.refresh,
                refreshEnabled: chrome?.canRefresh ?? false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Flutter-drawn macOS traffic lights for the side tab bar sidebar header
/// (`design-spec.md` §4, §8 E-20).
///
/// These three flat solid dots (no gradient, border, shadow, hover recolor
/// or `Tooltip` bubble) are the only visible traffic lights in the side tab
/// bar form. While the sidebar surface is visible, the native standard
/// buttons sit over them as a near-zero-alpha hit layer providing AppKit's
/// native hover menu and window actions; AppKit pushes hover enter/exit back
/// through [DesktopTrafficLights.hovered], which dims all three dots with
/// `scheme.scrim` lerp 0.18 and fades/scales in close/remove/open_in_full
/// glyphs. These dots keep `Semantics` labels and `onTap` fallbacks
/// (`windowManager.close()`, `minimize()` and `maximize`/`unmaximize` by
/// `isMaximized()`). Because the dots live in the header widget tree, they
/// move with the panel in the same frame.
class DesktopSidebarTrafficLights extends StatelessWidget {
  const DesktopSidebarTrafficLights({super.key});

  static const ValueKey<String> closeKey = ValueKey(
    'sidebar-traffic-light-close',
  );
  static const ValueKey<String> minimizeKey = ValueKey(
    'sidebar-traffic-light-minimize',
  );
  static const ValueKey<String> zoomKey = ValueKey(
    'sidebar-traffic-light-zoom',
  );

  // E-20: macOS platform traffic-light semantic colours (design-spec.md §8).
  static const Color closeColor = Color(0xFFFF5F57);
  static const Color minimizeColor = Color(0xFFFEBC2E);
  static const Color zoomColor = Color(0xFF28C840);

  /// Width of the three 12px dots plus the two 8px gaps between them (52).
  static const double width =
      AppSizes.trafficLightSize * 3 + AppSizes.trafficLightSpacing * 2;

  static Future<void> _toggleZoom() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<bool>(
      valueListenable: DesktopTrafficLights.hovered,
      builder: (context, hovered, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _TrafficLightDot(
              key: closeKey,
              baseColor: closeColor,
              hovered: hovered,
              icon: Icons.close,
              iconSize: 8,
              iconColor: scheme.scrim.withValues(alpha: 0.72),
              scrim: scheme.scrim,
              label: 'Close'.tl,
              onTap: () => unawaited(windowManager.close()),
            ),
            const SizedBox(width: AppSizes.trafficLightSpacing),
            _TrafficLightDot(
              key: minimizeKey,
              baseColor: minimizeColor,
              hovered: hovered,
              icon: Icons.remove,
              iconSize: 8,
              iconColor: scheme.scrim.withValues(alpha: 0.72),
              scrim: scheme.scrim,
              label: 'Minimize'.tl,
              onTap: () => unawaited(windowManager.minimize()),
            ),
            const SizedBox(width: AppSizes.trafficLightSpacing),
            _TrafficLightDot(
              key: zoomKey,
              baseColor: zoomColor,
              hovered: hovered,
              icon: Icons.open_in_full,
              iconSize: 7,
              iconColor: scheme.scrim.withValues(alpha: 0.72),
              scrim: scheme.scrim,
              label: 'Zoom'.tl,
              onTap: () => unawaited(_toggleZoom()),
            ),
          ],
        );
      },
    );
  }
}

class _TrafficLightDot extends StatelessWidget {
  const _TrafficLightDot({
    super.key,
    required this.baseColor,
    required this.hovered,
    required this.icon,
    required this.iconSize,
    required this.iconColor,
    required this.scrim,
    required this.label,
    required this.onTap,
  });

  final Color baseColor;
  final bool hovered;
  final IconData icon;
  final double iconSize;
  final Color iconColor;
  final Color scrim;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fill = hovered
        ? Color.lerp(baseColor, scrim, 0.18) ?? baseColor
        : baseColor;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: Curves.easeOut,
          decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
          child: SizedBox.square(
            dimension: AppSizes.trafficLightSize,
            child: Center(
              child: AnimatedOpacity(
                opacity: hovered ? 1 : 0,
                duration: AppMotion.fast,
                curve: Curves.easeOut,
                child: AnimatedScale(
                  scale: hovered ? 1 : 0.6,
                  duration: AppMotion.fast,
                  curve: Curves.easeOut,
                  child: Icon(icon, size: iconSize, color: iconColor),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Top-of-sidebar controls used when the side tab bar hides the independent
/// title bar on macOS and Linux.
///
/// It mirrors the title bar's sidebar switch and history controls while
/// keeping the window drag regions. On macOS the leading side carries the
/// Flutter-drawn [DesktopSidebarTrafficLights] (the single visible layer)
/// while the native buttons provide a near-zero-alpha hit layer over them
/// whenever the sidebar surface is visible; the row's [controlCenterY] center
/// line aligns the dots and navigation controls on one horizontal axis
/// (window content centers (26, 26), (46, 26), (66, 26)), and the remaining
/// blank area keeps dragging the window (`design-spec.md` §4, §7.1). Linux
/// renders no dots and keeps its existing layout.
class DesktopSidebarHeader extends StatelessWidget {
  const DesktopSidebarHeader({super.key});

  /// Vertical center of the header's navigation controls, counted from the
  /// top of the [AppSizes.titleBarHeight] row. The floating panel keeps its
  /// [AppSpacing.sm] inset on every side, so this row's center sits at
  /// [AppSpacing.sm] + [controlCenterY] inside the window
  /// (`design-spec.md` §4, §7.1).
  static const double controlCenterY = AppSizes.titleBarHeight / 2;

  static const double _trafficLightCenterStart =
      AppSpacing.sm +
      AppSizes.trafficLightLeadingInset +
      AppSizes.trafficLightSize / 2;
  static const double _trafficLightCenterStep =
      AppSizes.trafficLightSize + AppSizes.trafficLightSpacing;

  /// Single source of truth for the three dot centers in window content
  /// coordinates ((26, 26), (46, 26), (66, 26)); shared by the workspace's
  /// native overlay alignment and tests.
  static const List<Offset> trafficLightCenters = [
    Offset(_trafficLightCenterStart, _trafficLightCenterStart),
    Offset(
      _trafficLightCenterStart + _trafficLightCenterStep,
      _trafficLightCenterStart,
    ),
    Offset(
      _trafficLightCenterStart + 2 * _trafficLightCenterStep,
      _trafficLightCenterStart,
    ),
  ];

  /// Where the navigation controls start inside the sidebar panel on macOS:
  /// leading inset 12 + dot group 52 + one [AppSpacing.lg] (16) gap = 80.
  static const double macOSNavControlsLeading =
      AppSizes.trafficLightLeadingInset +
      DesktopSidebarTrafficLights.width +
      AppSpacing.lg;

  @override
  Widget build(BuildContext context) {
    final chrome = DesktopChromeScope.maybeOf(context);
    if (chrome == null) return const SizedBox.shrink();
    final isMacOS = desktopShellIsMacOS;
    return SizedBox(
      key: const ValueKey('desktop-sidebar-header'),
      height: AppSizes.titleBarHeight,
      child: Row(
        children: [
          if (isMacOS)
            const Padding(
              padding: EdgeInsets.only(left: AppSizes.trafficLightLeadingInset),
              child: DesktopSidebarTrafficLights(),
            )
          else
            const SizedBox(width: AppSpacing.sm),
          if (isMacOS) const SizedBox(width: AppSpacing.lg),
          DesktopWorkspaceNavControls(
            toggleKey: const ValueKey('sidebar-header-toggle'),
            backKey: const ValueKey('sidebar-header-back'),
            forwardKey: const ValueKey('sidebar-header-forward'),
            refreshKey: const ValueKey('sidebar-header-refresh'),
            onRefresh: chrome.refresh,
            refreshEnabled: chrome.canRefresh,
          ),
          const Expanded(
            child: DragToMoveArea(
              key: ValueKey('sidebar-drag-area'),
              child: SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Command center shared by live page filters and global search submission.
class DesktopSearchBox extends StatelessWidget {
  const DesktopSearchBox({super.key});

  @override
  Widget build(BuildContext context) {
    final chrome = DesktopChromeScope.maybeOf(context);
    if (chrome == null || !Breakpoints.isExpanded(context)) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final isReader = chrome.readerActions != null;
    final hint = isReader
        ? "Search chapters".tl
        : chrome.favoritesActive
        ? "Search favorites".tl
        : "Search".tl;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: BorderSide(
        color: scheme.shellBorder,
        width: AppSizes.hairline,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: SizedBox(
        width: AppSizes.commandCenterWidth,
        height: AppSizes.commandCenterHeight,
        child: TextField(
          controller: chrome.searchController,
          focusNode: chrome.searchFocusNode,
          style: const TextStyle(fontSize: AppFontSize.bodySmall),
          textInputAction: TextInputAction.search,
          onTap: chrome.focusSearch,
          onChanged: chrome.updateSearchQuery,
          onSubmitted: chrome.submitSearch,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: scheme.shellSurfaceHover,
            hintText: hint,
            hintStyle: TextStyle(
              fontSize: AppFontSize.bodySmall,
              color: scheme.shellForegroundMuted,
            ),
            prefixIcon: Icon(
              Icons.search,
              size: AppSizes.shellSearchIconSize,
              color: scheme.shellForegroundMuted,
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: AppSpacing.xl,
              minHeight: AppSpacing.xl,
            ),
            contentPadding: const EdgeInsets.symmetric(
              vertical: AppSpacing.xs,
              horizontal: AppSpacing.sm,
            ),
            border: border,
            enabledBorder: border,
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(
                color: scheme.accent,
                width: AppSizes.hairline,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared by the macOS native menu and the non-macOS fullscreen shortcut.
Future<void> toggleDesktopFullScreen() async {
  final full = await windowManager.isFullScreen();
  await windowManager.setFullScreen(!full);
}

void showDesktopAbout() {
  showAboutDialog(
    context: appNavigation.rootContext,
    applicationName: 'Venera-PC',
    applicationVersion: App.version,
    applicationLegalese: '© 2026 Lezy233',
    applicationIcon: const Icon(Icons.menu_book, size: 40),
  );
}
