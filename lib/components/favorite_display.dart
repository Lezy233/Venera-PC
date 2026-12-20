import 'package:flutter/material.dart';
import 'package:venera_next/components/button.dart';
import 'package:venera_next/components/menu.dart';
import 'package:venera_next/components/message.dart';
import 'package:venera_next/components/select.dart';
import 'package:venera_next/components/settings_save_state.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/global_preference_store.dart';
import 'package:venera_next/foundation/preferences.dart';
import 'package:venera_next/foundation/navigation_admission.dart';
import 'package:venera_next/foundation/translations.dart';

class FavoriteDisplayButton extends StatefulWidget {
  const FavoriteDisplayButton({
    super.key,
    this.preference = FavoritePreferences.displayMode,
    this.tooltip = 'Favorite display mode',
    this.includeColumns = true,
  });

  final Preference<String> preference;
  final String tooltip;
  final bool includeColumns;

  @override
  State<FavoriteDisplayButton> createState() => _FavoriteDisplayButtonState();
}

class _FavoriteDisplayButtonState
    extends SettingsSaveState<FavoriteDisplayButton>
    with ContextMenuOwner {
  bool get _gallery =>
      GlobalPreferenceStore(appdata.settings).read(widget.preference) ==
      'gallery';
  int get _columns => GlobalPreferenceStore(
    appdata.settings,
  ).read(FavoritePreferences.galleryColumns);
  @override
  Object get contextMenuIdentity => (_gallery, _columns);
  int _menuGeneration = 0;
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

  @override
  Widget build(BuildContext context) {
    contextMenus.revalidate();
    final gallery = _gallery;
    return protectSettings(
      Button.icon(
        icon: Icon(
          hasSettingsSaveError
              ? Icons.refresh
              : gallery
              ? Icons.grid_view
              : Icons.view_list,
        ),
        isLoading: savingSettings,
        tooltip: (hasSettingsSaveError ? 'Retry' : widget.tooltip).tl,
        onPressed: () {
          if (hasSettingsSaveError) {
            retrySettingsSave();
          } else {
            _openMenu(gallery);
          }
        },
      ),
    );
  }

  void _openMenu(bool gallery) {
    if (!acceptsSettingsChanges || !NavigationAdmission.allows(context)) return;
    final route = ModalRoute.of(context);
    final generation = ++_menuGeneration;
    final renderBox = context.findRenderObject() as RenderBox;
    final offset = renderBox.localToGlobal(Offset.zero);
    void select<T>(Preference<T> preference, T value) {
      if (!mounted ||
          !acceptsSettingsChanges ||
          generation != _menuGeneration ||
          !identical(ModalRoute.of(context), route) ||
          route?.isCurrent != true ||
          !NavigationAdmission.allows(context)) {
        return;
      }
      saveSetting(
        preference.key,
        () => appdata.updateSettings(
          (draft) => GlobalPreferenceStore(draft).write(preference, value),
        ),
      );
    }

    contextMenus.show(context, offset, _buildEntries(gallery, select));
  }

  List<MenuEntry> _buildEntries(
    bool gallery,
    void Function<T>(Preference<T>, T) select,
  ) {
    final columns = _columns;
    return [
      MenuEntry(
        icon: gallery ? Icons.view_list : Icons.check,
        text: 'List'.tl,
        onClick: () => select(widget.preference, 'list'),
      ),
      MenuEntry(
        icon: gallery ? Icons.check : Icons.grid_view,
        text: 'Gallery'.tl,
        onClick: () => select(widget.preference, 'gallery'),
      ),
      if (gallery && widget.includeColumns) ...[
        MenuEntry(
          icon: columns == FavoritePreferences.galleryColumns.defaultValue
              ? Icons.check
              : Icons.auto_awesome_mosaic_outlined,
          text: 'Auto'.tl,
          onClick: () => select(
            FavoritePreferences.galleryColumns,
            FavoritePreferences.galleryColumns.defaultValue,
          ),
        ),
        for (
          var count = FavoritePreferences.galleryColumns.min;
          count <= FavoritePreferences.galleryColumns.max;
          count++
        )
          MenuEntry(
            icon: columns == count ? Icons.check : Icons.grid_view_outlined,
            text: '@c columns'.tlParams({'c': count}),
            onClick: () => select(FavoritePreferences.galleryColumns, count),
          ),
      ],
    ];
  }
}

/// The favorites display section: cover/list mode plus gallery columns.
///
/// It is the inline form of [FavoriteDisplayButton]'s menu for the favorites
/// right panel and its narrow sheet/dialog, so every host saves through the
/// same `FavoritePreferences` path with the same settings save feedback.
class FavoriteDisplaySettings extends StatefulWidget {
  const FavoriteDisplaySettings({
    super.key,
    this.preference = FavoritePreferences.displayMode,
    this.includeColumns = true,
  });

  final Preference<String> preference;
  final bool includeColumns;

  @override
  State<FavoriteDisplaySettings> createState() =>
      _FavoriteDisplaySettingsState();
}

class _FavoriteDisplaySettingsState
    extends SettingsSaveState<FavoriteDisplaySettings> {
  bool get _gallery =>
      GlobalPreferenceStore(appdata.settings).read(widget.preference) ==
      'gallery';
  int get _columns => GlobalPreferenceStore(
    appdata.settings,
  ).read(FavoritePreferences.galleryColumns);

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

  bool get _editable =>
      acceptsSettingsChanges && !savingSettings && !hasSettingsSaveError;

  void _select<T>(Preference<T> preference, T value) {
    if (!mounted ||
        !acceptsSettingsChanges ||
        !NavigationAdmission.allows(context)) {
      return;
    }
    saveSetting(
      preference.key,
      () => appdata.updateSettings(
        (draft) => GlobalPreferenceStore(draft).write(preference, value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gallery = _gallery;
    final columnsPreference = FavoritePreferences.galleryColumns;
    final columns = _columns;
    final columnCounts = <int>[
      columnsPreference.defaultValue,
      for (
        var count = columnsPreference.min;
        count <= columnsPreference.max;
        count++
      )
        count,
    ];
    String columnLabel(int count) => count == columnsPreference.defaultValue
        ? 'Auto'.tl
        : '@c columns'.tlParams({'c': count});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DisplaySelectRow(
          title: 'Display',
          current: gallery ? 'Gallery'.tl : 'List'.tl,
          values: ['List'.tl, 'Gallery'.tl],
          onSelected: _editable
              ? (index) =>
                    _select(widget.preference, index == 0 ? 'list' : 'gallery')
              : null,
        ),
        if (gallery && widget.includeColumns)
          _DisplaySelectRow(
            title: 'Columns',
            current: columnLabel(columns),
            values: [for (final count in columnCounts) columnLabel(count)],
            onSelected: _editable
                ? (index) => _select(columnsPreference, columnCounts[index])
                : null,
          ),
        if (savingSettings || hasSettingsSaveError) settingsSaveStatus,
      ],
    );
  }
}

/// One labelled dropdown row, matching the sort and reading status rows of the
/// favorites panel.
class _DisplaySelectRow extends StatelessWidget {
  const _DisplaySelectRow({
    required this.title,
    required this.current,
    required this.values,
    required this.onSelected,
  });

  final String title;
  final String current;
  final List<String> values;
  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: 48,
      title: Text(
        title.tl,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      trailing: Select(
        current: current,
        values: values,
        minWidth: 96,
        onTap: onSelected == null
            ? null
            : (index) {
                if (index < 0 || index >= values.length) return;
                onSelected!(index);
              },
      ),
    );
  }
}

/// Opens [FavoriteDisplaySettings] as a bottom sheet on mobile and a dialog on
/// desktop: the narrow-window form of the favorites view entry for pages that
/// have no right panel to toggle.
Future<void> showFavoriteDisplaySettings(BuildContext context) {
  if (App.isMobile) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: const SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: FavoriteDisplaySettings(),
          ),
        ),
      ),
    );
  }
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => ContentDialog(
      content: const FavoriteDisplaySettings(),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).maybePop(),
          child: Text('Close'.tl),
        ),
      ],
    ),
  );
}
