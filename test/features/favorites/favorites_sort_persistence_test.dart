import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:venera_next/components/select.dart';
import 'package:venera_next/components/workspace_page_scope.dart';
import 'package:venera_next/features/comic_widgets/comic_list.dart';
import 'package:venera_next/features/favorites/favorite_order.dart';
import 'package:venera_next/features/favorites/favorites.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/favorites/local_favorites_page.dart';
import 'package:venera_next/features/favorites/side_bar.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/comic_type.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import 'package:venera_next/routing/app_navigation.dart';

/// The favorites sorting regression: each folder keeps its own persisted sort
/// when switching away and back, recreating the page or restarting the app.

late LocalFavoritesManager manager;
late HistoryManager history;

FavoriteItem _comic(String id, String folder, DateTime time) => FavoriteItem(
  id: '$folder-$id',
  name: '$folder $id',
  coverPath: '',
  author: 'Author',
  type: ComicType.local,
  tags: const [],
  favoriteTime: time,
);

Future<Directory> _prepare(
  WidgetTester tester, {
  String? directory,
  bool seed = true,
}) async {
  final root = directory == null
      ? Directory.systemTemp.createTempSync('favorites-sort-')
      : Directory(directory);
  final previousPath = App.dataPath;
  final previousSettings = Map<String, dynamic>.from(
    appdata.toJson()['settings'] as Map,
  );
  final previousImplicit = Map<String, dynamic>.from(appdata.implicitData);
  App.dataPath = root.path;
  App.cachePath = root.path;
  appdata.settings['language'] = 'en-US';
  appdata.settings['disableSyncFields'] = '';
  appdata.settings['favoritesDisplayMode'] = 'gallery';
  appdata.settings['favoritesFilterPanelOpen'] = true;
  if (seed) {
    appdata.implicitData = {
      'local_favorites_read_filter': 'All',
      'favoriteFolder': {'name': 'Alpha', 'isNetwork': false},
    };
  }
  manager = LocalFavoritesManager.independent();
  history = HistoryManager.create();
  await tester.runAsync(() async {
    await manager.init();
    await history.init();
    if (seed) {
      await manager.createFolder('Alpha');
      await manager.createFolder('Beta');
      // Insertion order differs from favorite time so manual, newest and
      // oldest all produce distinguishable visible orders.
      await manager.addComic(
        'Alpha',
        _comic('mid', 'Alpha', DateTime(2020, 6, 1)),
      );
      await manager.addComic(
        'Alpha',
        _comic('new', 'Alpha', DateTime(2020, 12, 1)),
      );
      await manager.addComic(
        'Alpha',
        _comic('old', 'Alpha', DateTime(2020, 1, 1)),
      );
      await manager.addComic(
        'Beta',
        _comic('only', 'Beta', DateTime(2020, 1, 1)),
      );
      await manager.debugWaitForHashedIdsRefresh();
    }
  });
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('window_manager'),
    (_) async => false,
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));
    await tester.runAsync(() async {
      await appdata.writeImplicitData();
      await manager.closeAndWait();
      history.close();
    });
    previousSettings.forEach((key, value) => appdata.settings[key] = value);
    appdata.implicitData = previousImplicit;
    App.dataPath = previousPath;
    if (directory == null) root.deleteSync(recursive: true);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      null,
    );
  });
  return root;
}

Widget _view(Widget child) => FavoritesScope(
  manager: manager,
  child: HistoryScope(manager: history, child: child),
);

Widget _local({String folder = 'Alpha'}) => LocalFavoritesPage(
  folder: folder,
  showFolders: () {},
  onFolderSelected: (_, _) {},
  updateFolderList: () {},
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
  for (var i = 0; i < 300 && !done; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(done, isTrue);
  expect(error, isNull);
  await tester.pump();
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await _flush(tester, appdata.writeImplicitData());
  await tester.pump(const Duration(milliseconds: 300));
}

Select _sortSelect(WidgetTester tester) => tester.widget<Select>(
  find.descendant(
    of: find.widgetWithText(ListTile, 'Sort'),
    matching: find.byType(Select),
  ),
);

Future<void> _chooseSort(WidgetTester tester, String label) async {
  final sortRow = find.widgetWithText(ListTile, 'Sort');
  await tester.tap(find.descendant(of: sortRow, matching: find.byType(Select)));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text(label).last);
  await _settle(tester);
}

Future<void> _selectFolder(WidgetTester tester, String folder) async {
  await tester.tap(
    find
        .descendant(
          of: find.byType(FavoritesFolderSidebar),
          matching: find.text(folder),
        )
        .first,
  );
  await _settle(tester);
}

List<String> _visibleOrder(WidgetTester tester) => tester
    .widget<SliverGridComics>(
      find.descendant(
        of: find.byType(LocalFavoritesPage),
        matching: find.byType(SliverGridComics),
      ),
    )
    .comics
    .map((comic) => comic.id)
    .toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  testWidgets('folder sort survives switching to another folder and back', (
    tester,
  ) async {
    await _prepare(tester);
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final record = WorkspaceRouteRecord(kind: WorkspacePageKind.favorites);
    final binding = WorkspacePageBinding(record, () {});
    addTearDown(binding.dispose);
    await tester.pumpWidget(
      _view(
        MaterialApp(
          navigatorKey: appNavigation.rootNavigatorKey,
          home: Scaffold(
            body: WorkspacePageScope(
              binding: binding,
              child: const FavoritesPage(),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);

    expect(_sortSelect(tester).current, 'Manual');
    expect(_visibleOrder(tester), ['Alpha-mid', 'Alpha-new', 'Alpha-old']);

    // Visiting another folder first must not freeze the page's view.
    await _selectFolder(tester, 'Beta');
    await _selectFolder(tester, 'Alpha');

    await _chooseSort(tester, 'Added (newest)');
    expect(_sortSelect(tester).current, 'Added (newest)');
    expect(_visibleOrder(tester), ['Alpha-new', 'Alpha-mid', 'Alpha-old']);

    await _selectFolder(tester, 'Beta');
    // Beta never chose a sort: it keeps its own default instead of
    // inheriting Alpha's choice.
    expect(_sortSelect(tester).current, 'Manual');
    expect(_visibleOrder(tester), ['Beta-only']);
    expect(
      manager.orderScopeMode(const FavoriteOrderScope.folder('Beta')),
      isNull,
    );

    await _selectFolder(tester, 'Alpha');
    expect(_sortSelect(tester).current, 'Added (newest)');
    expect(_visibleOrder(tester), ['Alpha-new', 'Alpha-mid', 'Alpha-old']);
  });

  testWidgets(
    'folder sort survives page recreation and restart with a stale workspace snapshot',
    (tester) async {
      final root = await _prepare(tester);
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _view(
          MaterialApp(
            navigatorKey: appNavigation.rootNavigatorKey,
            home: Scaffold(body: _local()),
          ),
        ),
      );
      await _settle(tester);
      await _chooseSort(tester, 'Added (newest)');
      expect(_sortSelect(tester).current, 'Added (newest)');
      expect(
        manager.orderScopeMode(const FavoriteOrderScope.folder('Alpha')),
        'timeNewest',
      );

      // Recreate the page: the stored mode is read back for this folder.
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.pumpWidget(
        _view(
          MaterialApp(
            navigatorKey: appNavigation.rootNavigatorKey,
            home: Scaffold(body: _local()),
          ),
        ),
      );
      await _settle(tester);
      expect(_sortSelect(tester).current, 'Added (newest)');
      expect(_visibleOrder(tester), ['Alpha-new', 'Alpha-mid', 'Alpha-old']);

      // Restart: a brand new store on the same data directory restores the
      // folder's own persisted sort. The restored workspace snapshot still
      // carries the old value and must not override the per-folder mode.
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.runAsync(() async {
        await appdata.writeImplicitData();
        await manager.closeAndWait();
      });
      manager = LocalFavoritesManager.independent();
      await tester.runAsync(() async {
        await manager.init();
        await manager.debugWaitForHashedIdsRefresh();
      });
      final record = WorkspaceRouteRecord(
        kind: WorkspacePageKind.favorites,
        view: {
          'favorites': {'folder': 'Alpha', 'network': false},
          'local-favorites': {'sort': 'manual'},
        },
      );
      final binding = WorkspacePageBinding(record, () {});
      addTearDown(binding.dispose);
      await tester.pumpWidget(
        _view(
          MaterialApp(
            navigatorKey: appNavigation.rootNavigatorKey,
            home: Scaffold(
              body: WorkspacePageScope(
                binding: binding,
                child: const FavoritesPage(),
              ),
            ),
          ),
        ),
      );
      await _settle(tester);
      expect(_sortSelect(tester).current, 'Added (newest)');
      expect(_visibleOrder(tester), ['Alpha-new', 'Alpha-mid', 'Alpha-old']);
      expect(root.existsSync(), isTrue);
    },
  );

  testWidgets('legacy implicit sort modes stay readable', (tester) async {
    await _prepare(tester, seed: false);
    await tester.runAsync(() async {
      await manager.createFolder('Alpha');
      await manager.addComic(
        'Alpha',
        _comic('mid', 'Alpha', DateTime(2020, 6, 1)),
      );
      await manager.addComic(
        'Alpha',
        _comic('new', 'Alpha', DateTime(2020, 12, 1)),
      );
      await manager.addComic(
        'Alpha',
        _comic('old', 'Alpha', DateTime(2020, 1, 1)),
      );
      await appdata.updateImplicit(
        (draft) =>
            draft['local_favorites_sort_modes'] = {'Alpha': 'timeOldest'},
      );
    });
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _view(
        MaterialApp(
          navigatorKey: appNavigation.rootNavigatorKey,
          home: Scaffold(body: _local()),
        ),
      ),
    );
    await _settle(tester);
    expect(_sortSelect(tester).current, 'Added (oldest)');
    expect(_visibleOrder(tester), ['Alpha-old', 'Alpha-mid', 'Alpha-new']);
    // Reading the legacy field must not invent a stored scope mode.
    expect(
      manager.orderScopeMode(const FavoriteOrderScope.folder('Alpha')),
      isNull,
    );
  });

  testWidgets('failed sort save is reported and restores the last saved mode', (
    tester,
  ) async {
    final root = await _prepare(tester);
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final messages = <String>[];
    registerShowMessageHandler((_, message) => messages.add(message));
    await tester.pumpWidget(
      _view(
        MaterialApp(
          navigatorKey: appNavigation.rootNavigatorKey,
          home: Scaffold(body: _local()),
        ),
      ),
    );
    await _settle(tester);
    await _chooseSort(tester, 'Added (oldest)');
    expect(_sortSelect(tester).current, 'Added (oldest)');
    expect(_visibleOrder(tester), ['Alpha-old', 'Alpha-mid', 'Alpha-new']);

    final db = sqlite3.open('${root.path}/local_favorite.db');
    addTearDown(db.dispose);
    db.execute(
      "CREATE TRIGGER fail_sort BEFORE UPDATE ON favorite_order_scopes "
      "WHEN NEW.scope_id = 'Alpha' "
      "BEGIN SELECT RAISE(ABORT, 'controlled sort failure'); END;",
    );
    await _chooseSort(tester, 'Added (newest)');
    expect(messages, contains('Could not save favorite order. Try again.'));
    expect(
      manager.orderScopeMode(const FavoriteOrderScope.folder('Alpha')),
      'timeOldest',
    );
    expect(_sortSelect(tester).current, 'Added (oldest)');
    expect(_visibleOrder(tester), ['Alpha-old', 'Alpha-mid', 'Alpha-new']);
  });
}
