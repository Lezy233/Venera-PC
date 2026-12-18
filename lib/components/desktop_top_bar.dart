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

class DesktopLayoutControls extends StatelessWidget {
  const DesktopLayoutControls({super.key});

  @override
  Widget build(BuildContext context) {
    final chrome = DesktopChromeScope.maybeOf(context);
    if (chrome == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: chrome,
      builder: (context, _) {
        final favorites = chrome.favoritesActive;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SidebarToggleButton(
              tooltip: _sidebarTooltip(
                favorites: favorites,
                available: chrome.leftAvailable,
                toggle: 'Toggle left sidebar',
              ),
              enabled: favorites && chrome.leftAvailable,
              expanded: chrome.leftExpanded,
              onTap: chrome.toggleLeftSidebar,
              mirrored: false,
            ),
            _SidebarToggleButton(
              tooltip: _sidebarTooltip(
                favorites: favorites,
                available: chrome.rightAvailable,
                toggle: 'Toggle right sidebar',
              ),
              enabled: favorites && chrome.rightAvailable,
              expanded: chrome.rightExpanded,
              onTap: chrome.toggleRightSidebar,
              mirrored: true,
            ),
          ],
        );
      },
    );
  }

  String _sidebarTooltip({
    required bool favorites,
    required bool available,
    required String toggle,
  }) {
    if (!favorites) return 'Only available on Favorites'.tl;
    if (!available) return 'No sidebar on this page'.tl;
    return toggle.tl;
  }
}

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

class _SidebarToggleButton extends StatelessWidget {
  const _SidebarToggleButton({
    required this.tooltip,
    required this.enabled,
    required this.expanded,
    required this.onTap,
    required this.mirrored,
  });

  final String tooltip;
  final bool enabled;
  final bool expanded;
  final VoidCallback onTap;
  final bool mirrored;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = !enabled
        ? scheme.disabledForeground
        : expanded
        ? scheme.accent
        : scheme.shellForegroundMuted;
    final icon = Image.asset(
      mirrored
          ? 'assets/vscode_layout_sidebar_right.png'
          : 'assets/vscode_layout_sidebar_left.png',
      width: AppSizes.shellIconSize,
      height: AppSizes.shellIconSize,
      color: color,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.high,
    );
    return IconButton(
      tooltip: tooltip,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      constraints: const BoxConstraints.tightFor(
        width: AppSizes.shellControlSize,
        height: AppSizes.shellControlSize,
      ),
      iconSize: AppSizes.shellIconSize,
      onPressed: enabled ? onTap : null,
      icon: icon,
    );
  }
}

/// Sidebar switch plus history controls, shared by the side tab bar's sidebar
/// header and the floating nav capsule that stands in for it while the
/// sidebar surface is folded (`design-spec.md` §4, §7.1).
///
/// Back and forward stay mounted while unavailable so the row keeps a stable
/// layout instead of letting the remaining buttons shift.
class DesktopWorkspaceNavControls extends StatelessWidget {
  const DesktopWorkspaceNavControls({
    super.key,
    this.toggleKey,
    this.backKey,
    this.forwardKey,
  });

  final Key? toggleKey;
  final Key? backKey;
  final Key? forwardKey;

  @override
  Widget build(BuildContext context) {
    final chrome = DesktopChromeScope.maybeOf(context);
    if (chrome == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final forward = chrome.workspaceActions?.forward;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DesktopBookshelfToggle(key: toggleKey),
        IconButton(
          key: backKey,
          tooltip: 'Back'.tl,
          onPressed: chrome.canGoBack ? chrome.goBack : null,
          icon: Icon(
            Icons.arrow_back,
            color: chrome.canGoBack ? null : scheme.disabledForeground,
          ),
        ),
        IconButton(
          key: forwardKey,
          tooltip: 'Go forward'.tl,
          onPressed: chrome.canForward && forward != null ? forward : null,
          icon: Icon(
            Icons.arrow_forward,
            color: chrome.canForward ? null : scheme.disabledForeground,
          ),
        ),
      ],
    );
  }
}

/// Floating nav capsule that keeps the sidebar switch and history controls in
/// the content's top-left corner while the side tab bar hides every sidebar
/// surface (`design-spec.md` §4, §7.1).
///
/// A `contentSurfaceHigh` pill of exactly [AppSizes.floatingNavHeight] with a
/// 1px `shellBorder` and [AppShadows.floating]. The surrounding workspace
/// MUST reserve [contentInset] at the top of the content so the capsule never
/// covers it, and MUST NOT mount this capsule while the sidebar header is on
/// screen — the two carry the same controls.
class DesktopFloatingNavCluster extends StatelessWidget {
  const DesktopFloatingNavCluster({super.key});

  static const ValueKey<String> clusterKey = ValueKey('floating-nav-cluster');
  static const ValueKey<String> toggleKey = ValueKey('floating-nav-toggle');
  static const ValueKey<String> backKey = ValueKey('floating-nav-back');
  static const ValueKey<String> forwardKey = ValueKey('floating-nav-forward');

  /// Top inset the content yields: the capsule plus an `AppSpacing.sm` gap
  /// above and below it.
  static const double contentInset =
      AppSizes.floatingNavHeight + AppSpacing.sm * 2;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      key: clusterKey,
      decoration: appSurface(
        color: scheme.contentSurfaceHigh,
        radius: AppRadius.pill,
        side: BorderSide(color: scheme.shellBorder, width: AppSizes.hairline),
        shadows: AppShadows.floating(scheme),
      ),
      child: const SizedBox(
        height: AppSizes.floatingNavHeight,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: DesktopWorkspaceNavControls(
            toggleKey: toggleKey,
            backKey: backKey,
            forwardKey: forwardKey,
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
/// keeping the window drag regions. On macOS the leading [DragToMoveArea]
/// keeps the native traffic lights' width reserved; the native visibility
/// bridge hooks in separately.
class DesktopSidebarHeader extends StatelessWidget {
  const DesktopSidebarHeader({super.key});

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
          const DesktopWorkspaceNavControls(
            toggleKey: ValueKey('sidebar-header-toggle'),
            backKey: ValueKey('sidebar-header-back'),
            forwardKey: ValueKey('sidebar-header-forward'),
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
