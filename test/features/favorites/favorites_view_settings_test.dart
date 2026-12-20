import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/favorite_display.dart';
import 'package:venera_next/components/layout.dart';
import 'package:venera_next/components/message.dart';
import 'package:venera_next/components/select.dart';
import 'package:venera_next/components/sidebar_resize_handle.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/comic_widgets/comic_list.dart';
import 'package:venera_next/features/comic_widgets/comic_tile.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/favorites/favorite_models.dart';
import 'package:venera_next/features/favorites/favorite_order.dart';
import 'package:venera_next/features/favorites/favorites_header_controls.dart';
import 'package:venera_next/features/favorites/favorites_manager.dart';
import 'package:venera_next/features/favorites/favorites_page.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/favorites/local_favorites_page.dart';
import 'package:venera_next/features/favorites/network_favorites_page.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/comic_type.dart';
import 'package:venera_next/foundation/global_preference_store.dart';
import 'package:venera_next/foundation/res.dart';
import 'package:venera_next/routing/app_navigation.dart';

/// T6:F — the favorites right panel and its narrow sheet/dialog own display
/// (mode and columns), sort, reading status, creators and tags; the header
/// keeps only the single view & filter switch (`design-spec.md` §7.5).

const _kViewFilterSwitch = ValueKey('favorites-view-filter-switch');

late LocalFavoritesManager manager;
late HistoryManager history;

FavoriteItem _comic(String id, String author, String tag) => FavoriteItem(
  id: id,
  name: id,
  coverPath: '',
  author: author,
  type: ComicType.local,
  tags: ['author:$author', tag],
);

GlobalPreferenceStore _prefs() => GlobalPreferenceStore(appdata.settings);

Widget _host(Widget child) => FavoritesScope(
  manager: manager,
  child: HistoryScope(
    manager: history,
    child: MaterialApp(
      navigatorKey: appNavigation.rootNavigatorKey,
      home: Scaffold(body: child),
    ),
  ),
);

Future<void> _flush(WidgetTester tester, Future<void> operation) async {
  var done = false;
  Object? error;
  operation.then(
    (_) => done = true,
    onError: (Object e) {
      error = e;
      done = true;
    },
  );
  for (var i = 0; i < 500 && !done; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(done, isTrue);
  expect(error, isNull);
  await tester.pump();
}

/// Drains the admitted settings queue and lets the animations settle, so a
/// persisted preference is readable from the live maps and from disk.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await _flush(tester, appdata.writeImplicitData());
  await tester.pumpAndSettle();
}

Future<Directory> _prepare(
  WidgetTester tester, {
  required double width,
  bool folder = true,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final root = Directory.systemTemp.createTempSync('favorites-view-settings-');
  final previousPath = App.dataPath;
  final previousCache = App.cachePath;
  final previousSettings = Map<String, dynamic>.from(
    appdata.toJson()['settings'] as Map,
  );
  final previousImplicit = Map<String, dynamic>.from(appdata.implicitData);
  App.dataPath = root.path;
  App.cachePath = root.path;
  appdata.settings['language'] = 'en-US';
  appdata.settings['disableSyncFields'] = '';
  appdata.settings['workspaceTabBarPosition'] = 'top';
  appdata.settings['blockedWords'] = <String>[];
  appdata.settings['favoritesDisplayMode'] = 'gallery';
  appdata.settings['favoritesGalleryColumns'] = 0;
  appdata.settings['favoritesFilterPanelOpen'] = false;
  appdata.settings['favoritesFilterPanelWidth'] = 320;
  appdata.implicitData = {
    'local_favorites_read_filter': 'All',
    'local_favorites_author_expanded': true,
    'local_favorites_tag_expanded': true,
    if (folder) 'favoriteFolder': {'name': 'A', 'isNetwork': false},
  };
  configureComicWidgets(
    favoriteDisplayStateResolver: () => ComicFavoriteDisplayState(
      isGallery: _prefs().read(FavoritePreferences.displayMode) == 'gallery',
      galleryColumns: _prefs().read(FavoritePreferences.galleryColumns),
    ),
  );
  manager = LocalFavoritesManager.independent();
  history = HistoryManager.create();
  await tester.runAsync(() async {
    await manager.init();
    await history.init();
    await manager.createFolder('A');
    await manager.createFolder('B');
    await manager.addComic('A', _comic('one', 'Creator One', 'Action'));
    await manager.addComic('A', _comic('two', 'Creator Two', 'Comedy'));
    await manager.debugWaitForHashedIdsRefresh();
  });
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('window_manager'),
    (_) async => false,
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      await appdata.writeImplicitData();
      await manager.closeAndWait();
      history.close();
    });
    configureComicWidgets();
    previousSettings.forEach((key, value) => appdata.settings[key] = value);
    appdata.implicitData = previousImplicit;
    App.dataPath = previousPath;
    App.cachePath = previousCache;
    root.deleteSync(recursive: true);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      null,
    );
  });
  return root;
}

Map<String, dynamic> _savedSettings(Directory root) =>
    (jsonDecode(File('${root.path}/appdata.json').readAsStringSync())
            as Map<String, dynamic>)['settings']
        as Map<String, dynamic>;

Select _selectFor(WidgetTester tester, String title) => tester.widget<Select>(
  find.descendant(
    of: find.widgetWithText(ListTile, title),
    matching: find.byType(Select),
  ),
);

/// Opens one panel/dialog dropdown and picks [label] from its floating menu.
Future<void> _choose(WidgetTester tester, String title, String label) async {
  final row = find.widgetWithText(ListTile, title);
  await tester.tap(find.descendant(of: row, matching: find.byType(Select)));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text(label).last);
  await _settle(tester);
}

Future<void> _togglePanel(WidgetTester tester) async {
  await tester.tap(find.byKey(_kViewFilterSwitch));
  await _settle(tester);
}

IconButton _switchButton(WidgetTester tester, {Key? key}) =>
    tester.widget<IconButton>(
      find.descendant(
        of: key == null ? find.byType(FavoritesDisplaySwitch) : find.byKey(key),
        matching: find.byType(IconButton),
      ),
    );

SliverGridDelegateWithComics _grid(WidgetTester tester) =>
    tester
            .widget<SliverGrid>(
              find.descendant(
                of: find.byType(SliverGridComics),
                matching: find.byType(SliverGrid),
              ),
            )
            .gridDelegate
        as SliverGridDelegateWithComics;

ComicTile _tile(WidgetTester tester) =>
    tester.widget<ComicTile>(find.byType(ComicTile).first);

/// An empty grid leaves its sliver offstage, so read it without the default
/// offstage skip.
List<String> _visibleIds(WidgetTester tester) => tester
    .widget<SliverGridComics>(
      find.byType(SliverGridComics, skipOffstage: false),
    )
    .comics
    .map((comic) => comic.id)
    .toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  testWidgets(
    'wide right panel owns display, sort and filters and persists them',
    (tester) async {
      final root = await _prepare(tester, width: 1280);
      await tester.pumpWidget(_host(const FavoritesPage()));
      await tester.pumpAndSettle();

      // The header keeps no standalone display button and no dialog entry.
      expect(find.byType(FavoriteDisplayButton), findsNothing);
      expect(find.byTooltip('Favorite display mode'), findsNothing);
      expect(find.byTooltip('Filter'), findsNothing);
      expect(find.byKey(_kViewFilterSwitch), findsOneWidget);
      expect(find.text('Display'), findsNothing);

      await _togglePanel(tester);
      expect(_prefs().read(LayoutPreferences.favoritesFilterPanelOpen), isTrue);

      // Five groups, top to bottom: display, sort, reading status, creators
      // and tags.
      double topOf(String title) => tester.getTopLeft(find.text(title)).dy;
      for (final title in [
        'Display',
        'Columns',
        'Sort',
        'Filter reading status',
        'Author',
        'Tags',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      expect(topOf('Display'), lessThan(topOf('Columns')));
      expect(topOf('Columns'), lessThan(topOf('Sort')));
      expect(topOf('Sort'), lessThan(topOf('Filter reading status')));
      expect(topOf('Filter reading status'), lessThan(topOf('Author')));
      expect(topOf('Author'), lessThan(topOf('Tags')));

      // Display mode switches the grid; the columns row only exists in
      // gallery mode.
      expect(_selectFor(tester, 'Display').current, 'Gallery');
      expect(_grid(tester).forceDetailed, isFalse);
      await _choose(tester, 'Display', 'List');
      expect(_prefs().read(FavoritePreferences.displayMode), 'list');
      expect(find.text('Columns'), findsNothing);
      expect(_grid(tester).forceDetailed, isTrue);
      expect(_grid(tester).galleryColumns, isNull);
      expect(_tile(tester).displayMode, ComicTileDisplayMode.detailed);

      await _choose(tester, 'Display', 'Gallery');
      expect(_prefs().read(FavoritePreferences.displayMode), 'gallery');
      await _choose(tester, 'Columns', '4 columns');
      expect(_prefs().read(FavoritePreferences.galleryColumns), 4);
      expect(_grid(tester).galleryColumns, 4);
      expect(_grid(tester).forceDetailed, isFalse);
      expect(_tile(tester).displayMode, ComicTileDisplayMode.gallery);
      expect(_savedSettings(root)['favoritesDisplayMode'], 'gallery');
      expect(_savedSettings(root)['favoritesGalleryColumns'], 4);

      // Sort stays a per-folder persisted choice.
      await _choose(tester, 'Sort', 'Added (newest)');
      expect(
        manager.orderScopeMode(const FavoriteOrderScope.folder('A')),
        'timeNewest',
      );
      expect(
        (appdata.implicitData['local_favorites_sort_modes'] as Map)['A'],
        'timeNewest',
      );

      // Creator, tag and reading status filters apply and persist.
      await tester.tap(find.widgetWithText(FilterChip, 'Creator One'));
      await _settle(tester);
      expect(appdata.implicitData['local_favorites_author_filter'], [
        'Creator One',
      ]);
      expect(_visibleIds(tester), ['one']);
      await tester.tap(find.widgetWithText(FilterChip, 'Action'));
      await _settle(tester);
      expect(appdata.implicitData['local_favorites_tag_filter'], ['Action']);
      expect(_visibleIds(tester), ['one']);
      await _choose(tester, 'Filter reading status', 'Completed');
      expect(appdata.implicitData['local_favorites_read_filter'], 'Completed');
      // Nothing is finished, so the completed filter empties the folder.
      expect(_visibleIds(tester), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'narrow dialog carries the same groups and saves through the same paths',
    (tester) async {
      final root = await _prepare(tester, width: 800);
      await tester.pumpWidget(_host(const FavoritesPage()));
      await tester.pumpAndSettle();

      expect(find.byType(FavoriteDisplayButton), findsNothing);
      // No right panel at this width: the switch opens the dialog instead.
      expect(find.text('Sort'), findsNothing);
      await _togglePanel(tester);
      expect(find.text('Confirm'), findsOneWidget);
      for (final title in [
        'Display',
        'Columns',
        'Sort',
        'Filter reading status',
        'Author',
        'Tags',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }

      // Display saves immediately, through the panel's preference path.
      await _choose(tester, 'Columns', '4 columns');
      expect(_prefs().read(FavoritePreferences.galleryColumns), 4);
      expect(_savedSettings(root)['favoritesGalleryColumns'], 4);
      await _choose(tester, 'Display', 'List');
      expect(_prefs().read(FavoritePreferences.displayMode), 'list');
      expect(find.text('Columns'), findsNothing);
      expect(_grid(tester).forceDetailed, isTrue);
      await _choose(tester, 'Display', 'Gallery');
      expect(_prefs().read(FavoritePreferences.displayMode), 'gallery');

      // Sort and filters wait for the dialog's own confirmation.
      await _choose(tester, 'Sort', 'Added (newest)');
      await _choose(tester, 'Filter reading status', 'UnCompleted');
      await tester.tap(find.widgetWithText(FilterChip, 'Creator Two'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(FilterChip, 'Comedy'));
      await _settle(tester);
      expect(
        manager.orderScopeMode(const FavoriteOrderScope.folder('A')),
        isNull,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
      await _settle(tester);

      expect(find.text('Confirm'), findsNothing);
      expect(
        manager.orderScopeMode(const FavoriteOrderScope.folder('A')),
        'timeNewest',
      );
      expect(
        (appdata.implicitData['local_favorites_sort_modes'] as Map)['A'],
        'timeNewest',
      );
      expect(
        appdata.implicitData['local_favorites_read_filter'],
        'UnCompleted',
      );
      expect(appdata.implicitData['local_favorites_author_filter'], [
        'Creator Two',
      ]);
      expect(appdata.implicitData['local_favorites_tag_filter'], ['Comedy']);
      expect(_visibleIds(tester), ['two']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'narrow bottom sheet carries the same groups and applies at once',
    (tester) async {
      final root = await _prepare(tester, width: 390);
      await tester.pumpWidget(_host(const FavoritesPage()));
      await tester.pumpAndSettle();

      expect(find.byType(FavoriteDisplayButton), findsNothing);
      // Mobile opens the bottom sheet instead of the dialog; this host is not
      // mobile, so drive that branch of the page directly.
      (tester.state(find.byType(LocalFavoritesPage)) as dynamic)
          .showFilterSheetForTesting();
      await _settle(tester);

      for (final title in [
        'Display',
        'Columns',
        'Sort',
        'Filter reading status',
        'Author',
        'Tags',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }

      // The sheet applies every group immediately, display through the same
      // preference path as the panel.
      await _choose(tester, 'Columns', '4 columns');
      expect(_prefs().read(FavoritePreferences.galleryColumns), 4);
      expect(_savedSettings(root)['favoritesGalleryColumns'], 4);
      await _choose(tester, 'Display', 'List');
      expect(_prefs().read(FavoritePreferences.displayMode), 'list');
      expect(find.text('Columns'), findsNothing);
      await _choose(tester, 'Sort', 'Added (newest)');
      expect(
        manager.orderScopeMode(const FavoriteOrderScope.folder('A')),
        'timeNewest',
      );
      await _choose(tester, 'Filter reading status', 'UnCompleted');
      expect(
        appdata.implicitData['local_favorites_read_filter'],
        'UnCompleted',
      );
      await tester.tap(find.widgetWithText(FilterChip, 'Creator One'));
      await _settle(tester);
      expect(appdata.implicitData['local_favorites_author_filter'], [
        'Creator One',
      ]);
      expect(_visibleIds(tester), ['one']);

      // Dismissing the sheet leaves the page as it was.
      await tester.tapAt(const Offset(195, 5));
      await _settle(tester);
      expect(find.text('Display'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'wide header keeps one switch and never opens the filter dialog',
    (tester) async {
      await _prepare(tester, width: 1280);
      await tester.pumpWidget(_host(const FavoritesPage()));
      await tester.pumpAndSettle();

      expect(find.byType(FavoriteDisplayButton), findsNothing);
      expect(find.byTooltip('Favorite display mode'), findsNothing);
      expect(find.byTooltip('Filter'), findsNothing);
      expect(find.byTooltip('View and filter'), findsOneWidget);

      await _togglePanel(tester);
      expect(find.text('Confirm'), findsNothing);
      expect(find.byType(ContentDialog), findsNothing);
      expect(find.text('Display'), findsOneWidget);
      expect(find.text('Sort'), findsOneWidget);

      // The panel stays resizable and keeps its open state across a rebuild.
      final handle = find.descendant(
        of: find.byType(LocalFavoritesPage),
        matching: find.byType(SidebarResizeHandle),
      );
      expect(handle, findsOneWidget);
      await tester.drag(handle, const Offset(-40, 0));
      await _settle(tester);
      expect(
        _prefs().read(LayoutPreferences.favoritesFilterPanelWidth),
        greaterThan(320),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(const FavoritesPage()));
      await tester.pumpAndSettle();
      expect(find.text('Display'), findsOneWidget);
      expect(_prefs().read(LayoutPreferences.favoritesFilterPanelOpen), isTrue);

      await _togglePanel(tester);
      expect(find.text('Display'), findsNothing);
      expect(
        _prefs().read(LayoutPreferences.favoritesFilterPanelOpen),
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('switch indicator follows non-default sort and filters only', (
    tester,
  ) async {
    await _prepare(tester, width: 1280);
    await tester.pumpWidget(_host(const FavoritesPage()));
    await tester.pumpAndSettle();
    final accent = Theme.of(
      tester.element(find.byKey(_kViewFilterSwitch)),
    ).colorScheme.accent;
    expect(_switchButton(tester, key: _kViewFilterSwitch).color, isNull);

    // A non-default display alone is not an active filter or sort.
    await _togglePanel(tester);
    await _choose(tester, 'Columns', '4 columns');
    await _togglePanel(tester);
    expect(find.text('Display'), findsNothing);
    expect(_switchButton(tester, key: _kViewFilterSwitch).color, isNull);

    await _togglePanel(tester);
    await _choose(tester, 'Sort', 'Added (newest)');
    await _togglePanel(tester);
    expect(_switchButton(tester, key: _kViewFilterSwitch).color, accent);

    await _togglePanel(tester);
    await _choose(tester, 'Sort', 'Manual');
    await _togglePanel(tester);
    expect(_switchButton(tester, key: _kViewFilterSwitch).color, isNull);

    await _togglePanel(tester);
    await _choose(tester, 'Filter reading status', 'UnCompleted');
    await _togglePanel(tester);
    expect(_switchButton(tester, key: _kViewFilterSwitch).color, accent);

    await _togglePanel(tester);
    await _choose(tester, 'Filter reading status', 'All');
    await _togglePanel(tester);
    expect(_switchButton(tester, key: _kViewFilterSwitch).color, isNull);

    await _togglePanel(tester);
    await tester.tap(find.widgetWithText(FilterChip, 'Creator One'));
    await _settle(tester);
    await _togglePanel(tester);
    expect(_switchButton(tester, key: _kViewFilterSwitch).color, accent);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unselected folder page keeps the single disabled switch', (
    tester,
  ) async {
    await _prepare(tester, width: 1280, folder: false);
    await tester.pumpWidget(_host(const FavoritesPage()));
    await tester.pumpAndSettle();

    expect(find.text('Unselected'), findsOneWidget);
    expect(find.byType(LocalFavoritesPage), findsNothing);
    expect(find.byType(FavoriteDisplayButton), findsNothing);
    expect(find.byKey(_kViewFilterSwitch), findsOneWidget);
    expect(_switchButton(tester, key: _kViewFilterSwitch).onPressed, isNull);
    expect(find.byTooltip('No sidebar on this page'), findsOneWidget);
    expect(find.text('Display'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('network favorites header keeps one switch that owns display', (
    tester,
  ) async {
    final root = await _prepare(tester, width: 1280);
    final data = FavoriteData(
      key: 'test',
      title: 'Remote',
      multiFolder: false,
      loadComic: (page, [folder]) async => const Res(<Comic>[]),
      loadNext: null,
    );
    await tester.pumpWidget(
      _host(NetworkFavoritePage(data, showFolders: () {})),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FavoriteDisplayButton), findsNothing);
    expect(find.byType(FavoritesDisplaySwitch), findsOneWidget);
    expect(find.byTooltip('View and filter'), findsOneWidget);
    expect(_switchButton(tester).color, isNull);

    await tester.tap(find.byTooltip('View and filter'));
    await _settle(tester);
    expect(find.text('Display'), findsOneWidget);
    expect(find.text('Columns'), findsOneWidget);
    // Network favorites own no sort or filter state.
    expect(find.text('Sort'), findsNothing);
    expect(find.text('Filter reading status'), findsNothing);

    await _choose(tester, 'Columns', '4 columns');
    expect(_prefs().read(FavoritePreferences.galleryColumns), 4);
    expect(_savedSettings(root)['favoritesGalleryColumns'], 4);
    await tester.tap(find.text('Close'));
    await _settle(tester);
    expect(find.text('Display'), findsNothing);

    // The indicator follows the non-default display it owns.
    final accent = Theme.of(
      tester.element(find.byType(FavoritesDisplaySwitch)),
    ).colorScheme.accent;
    expect(_switchButton(tester).color, accent);
    expect(tester.takeException(), isNull);
  });

  testWidgets('network favorites folder page keeps the same single switch', (
    tester,
  ) async {
    await _prepare(tester, width: 1280);
    final data = FavoriteData(
      key: 'test',
      title: 'Remote',
      multiFolder: true,
      loadComic: (page, [folder]) async => const Res(<Comic>[]),
      loadNext: null,
      loadFolders: ([comicId]) async => const Res({'remote': 'Remote folder'}),
    );
    await tester.pumpWidget(
      _host(NetworkFavoritePage(data, showFolders: () {})),
    );
    await tester.pumpAndSettle();

    expect(find.text('Remote folder'), findsOneWidget);
    expect(find.byType(FavoriteDisplayButton), findsNothing);
    await tester.tap(find.text('Remote folder'));
    await tester.pumpAndSettle();

    expect(find.byType(FavoriteDisplayButton), findsNothing);
    expect(find.byType(FavoritesDisplaySwitch), findsOneWidget);
    expect(find.byTooltip('View and filter'), findsOneWidget);
    await tester.tap(find.byTooltip('View and filter'));
    await _settle(tester);
    expect(find.text('Display'), findsOneWidget);
    await _choose(tester, 'Display', 'List');
    expect(_prefs().read(FavoritePreferences.displayMode), 'list');
    expect(tester.takeException(), isNull);
  });
}
