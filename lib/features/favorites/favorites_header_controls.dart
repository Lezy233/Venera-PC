import 'package:flutter/material.dart';
import 'package:venera_next/components/favorite_display.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/favorites/favorites_constants.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/global_preference_store.dart';
import 'package:venera_next/foundation/translations.dart';

/// Favorites page header switch that owns the folder bar
/// (`design-spec.md` §7.5).
///
/// The shell no longer renders a favorites-only sidebar switch, so the page
/// header leading side is the single entry: wide layouts fold and unfold the
/// page-internal folder bar, narrow layouts open the overlay folder selector.
class FavoritesFolderBarSwitch extends StatelessWidget {
  const FavoritesFolderBarSwitch({
    super.key,
    required this.expanded,
    required this.onToggle,
    required this.onOpenSelector,
  });

  /// Whether the page-internal folder bar is showing. Wide layouts only.
  final bool expanded;

  /// Wide layouts: fold or unfold the page-internal folder bar.
  final VoidCallback onToggle;

  /// Narrow layouts: open the overlay folder selector.
  final VoidCallback onOpenSelector;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (context.width <= favoritesTwoPanelChangeWidth) {
      return IconButton(
        tooltip: 'Folders'.tl,
        color: scheme.primary,
        icon: const Icon(Icons.menu),
        onPressed: onOpenSelector,
      );
    }
    return IconButton(
      tooltip: 'Toggle left sidebar'.tl,
      color: expanded ? scheme.accent : null,
      icon: const Icon(Icons.view_sidebar_outlined),
      onPressed: onToggle,
    );
  }
}

/// Favorites page header switch for the single view & filter entry
/// (`design-spec.md` §7.5).
///
/// Wide layouts toggle the page's right panel; narrow layouts open the filter
/// sheet/dialog. A non-default sort or an active filter lights the switch up,
/// so it doubles as the indicator for the collapsed panel.
class FavoritesViewFilterSwitch extends StatelessWidget {
  const FavoritesViewFilterSwitch({
    super.key,
    required this.wide,
    required this.active,
    required this.panelOpen,
    required this.onPressed,
    this.tooltip = 'View and filter',
  });

  /// Whether the wide two-panel layout owns a right panel on this page.
  final bool wide;

  /// Whether a non-default sort or any filter is applied.
  final bool active;

  /// Wide layouts only: whether the right panel is currently open.
  final bool panelOpen;

  /// Wide layouts toggle the right panel, narrow layouts open the sheet.
  final VoidCallback? onPressed;

  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip.tl,
      color: active || (wide && panelOpen) ? scheme.accent : null,
      icon: const Icon(Icons.tune),
      onPressed: onPressed,
    );
  }
}

/// The same single view & filter entry for favorites pages that own no right
/// panel and no sort or filter state (network favorites): it opens the display
/// section the panel shows and lights up while the display is not the default.
class FavoritesDisplaySwitch extends StatefulWidget {
  const FavoritesDisplaySwitch({super.key});

  @override
  State<FavoritesDisplaySwitch> createState() => _FavoritesDisplaySwitchState();
}

class _FavoritesDisplaySwitchState extends State<FavoritesDisplaySwitch> {
  @override
  void initState() {
    appdata.settings.addListener(_onSettingsChanged);
    super.initState();
  }

  @override
  void dispose() {
    appdata.settings.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  bool get _active {
    final store = GlobalPreferenceStore(appdata.settings);
    return store.read(FavoritePreferences.displayMode) !=
            FavoritePreferences.displayMode.defaultValue ||
        store.read(FavoritePreferences.galleryColumns) !=
            FavoritePreferences.galleryColumns.defaultValue;
  }

  @override
  Widget build(BuildContext context) => FavoritesViewFilterSwitch(
    wide: false,
    active: _active,
    panelOpen: false,
    onPressed: () => showFavoriteDisplaySettings(context),
  );
}
