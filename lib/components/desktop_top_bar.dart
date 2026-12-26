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

/// Top-of-sidebar controls used when the side tab bar hides the independent
/// title bar on macOS and Linux.
///
/// It mirrors the title bar's sidebar switch and history controls while
/// keeping the window drag regions. On macOS the leading slot reserves the
/// width of the native standard window buttons, which AppKit moves into the
/// sidebar panel while this header is mounted: the header asks for
/// [nativeTrafficLightsCenter] on mount and hands AppKit its own placement
/// back on unmount, so the shell never draws window buttons of its own and the
/// zoom button keeps its Move & Resize / Fill & Arrange / Enter Full Screen
/// hover menu (`design-spec.md` §4, §7.1). Linux reserves no slot and never
/// asks native code for anything.
class DesktopSidebarHeader extends StatefulWidget {
  const DesktopSidebarHeader({super.key});

  /// Vertical center of the header's navigation controls, counted from the
  /// top of the [AppSizes.titleBarHeight] row. The floating panel keeps its
  /// [AppSpacing.sm] inset on every side, so this row's center sits at
  /// [AppSpacing.sm] + [controlCenterY] inside the window
  /// (`design-spec.md` §4, §7.1).
  static const double controlCenterY = AppSizes.titleBarHeight / 2;

  /// Where the navigation controls start inside the sidebar panel on macOS:
  /// the reserved native button slot plus one [AppSpacing.md] gap.
  static const double macOSNavControlsLeading =
      AppSizes.macTrafficLightsWidth + AppSpacing.md;

  /// Distance between the window's top/leading edges and the nearest edge of
  /// the native traffic lights: the panel's [AppSpacing.sm] inset plus
  /// [AppSizes.trafficLightLeadingInset].
  static const double nativeTrafficLightsInset =
      AppSpacing.sm + AppSizes.trafficLightLeadingInset;

  /// Target center of the native close button in window content coordinates
  /// (origin top-left, y growing down): [nativeTrafficLightsInset] plus the
  /// button's radius, i.e. (26, 26). AppKit shifts the three standard buttons
  /// together and keeps their current native relative spacing (23pt between
  /// centers on macOS 27, about 20pt on older systems), so the other two
  /// centers follow the system rather than a hard-coded gap
  /// (`design-spec.md` §4, §7.1).
  static const Offset nativeTrafficLightsCenter = Offset(
    nativeTrafficLightsInset + AppSizes.trafficLightSize / 2,
    nativeTrafficLightsInset + AppSizes.trafficLightSize / 2,
  );

  @override
  State<DesktopSidebarHeader> createState() => _DesktopSidebarHeaderState();
}

class _DesktopSidebarHeaderState extends State<DesktopSidebarHeader> {
  /// How many headers currently hold the native buttons at the aligned center.
  /// The pinned sidebar and the hover preview never stay mounted together, but
  /// the replacement header mounts during the build phase while the old one is
  /// only disposed at the end of the frame, so resetting on a bare `dispose`
  /// would drop the center the new header just asked for. The reset therefore
  /// waits for the frame to finish and only goes out once nothing holds the
  /// target any more.
  static int _holders = 0;

  @override
  void initState() {
    super.initState();
    _holders++;
    DesktopTrafficLights.shared.alignCenter(
      DesktopSidebarHeader.nativeTrafficLightsCenter,
    );
  }

  @override
  void dispose() {
    _holders--;
    if (_holders == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_holders != 0) return;
        DesktopTrafficLights.shared.alignCenter(null);
      });
    }
    super.dispose();
  }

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
            const DragToMoveArea(
              key: ValueKey('sidebar-traffic-lights-slot'),
              child: SizedBox(
                height: double.infinity,
                width: AppSizes.macTrafficLightsWidth,
              ),
            )
          else
            const SizedBox(width: AppSpacing.sm),
          if (isMacOS) const SizedBox(width: AppSpacing.md),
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
