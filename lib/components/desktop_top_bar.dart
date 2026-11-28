import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:venera_next/design_system/breakpoints.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/routing/app_navigation.dart';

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

class DesktopBookshelfToggle extends StatelessWidget {
  const DesktopBookshelfToggle({super.key});
  @override
  Widget build(BuildContext context) {
    final chrome = DesktopChromeScope.maybeOf(context);
    if (chrome?.bookshelfAvailable != true) return const SizedBox.shrink();
    return Semantics(
      toggled: chrome!.bookshelfExpanded,
      child: IconButton(
        tooltip: 'Toggle bookshelf'.tl,
        icon: const Icon(
          Icons.view_sidebar_outlined,
          size: AppSizes.shellIconSize,
        ),
        onPressed: chrome.toggleBookshelf,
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
