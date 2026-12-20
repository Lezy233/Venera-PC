import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/select.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/features/favorites/author_shelf.dart';
import 'package:venera_next/features/favorites/favorite_models.dart';
import 'package:venera_next/features/favorites/favorites_constants.dart';
import 'package:venera_next/features/favorites/favorites_manager.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/favorites/local_favorites_page.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/app_data_operations.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/comic_type.dart';
import '../../components/sidebar_presentation_test.dart' show settleSidebarWork;

/// T6:H — the all folder filters by creator across every favorite folder and
/// groups the matches per folder (`design-spec.md` §7.5, `favorites/author-views`).

class _History extends Fake implements HistoryManager {
  @override
  History? find(String id, ComicType type) => null;
}

FavoriteItem _comic(String id, List<String> authors) => FavoriteItem(
  id: id,
  name: id,
  coverPath: '',
  author: '',
  type: ComicType.local,
  tags: [for (final author in authors) 'author:$author'],
);

Finder headerKey(String folder) => find.byKey(
  ValueKey(('favorite-folder-group-header', localAllFolderLabel, folder)),
);

Finder nameKey(String folder) => find.byKey(
  ValueKey(('favorite-folder-group-name', localAllFolderLabel, folder)),
);

Finder countKey(String folder) => find.byKey(
  ValueKey(('favorite-folder-group-count', localAllFolderLabel, folder)),
);

Finder gridKey(String folder) => find.byKey(
  ValueKey(('favorite-folder-group-grid', localAllFolderLabel, folder)),
);

String countText(WidgetTester tester, String folder) => tester
    .widget<Text>(
      find.descendant(of: countKey(folder), matching: find.byType(Text)),
    )
    .data!;

/// Ids of the cards in one folder group, in display order.
List<String> groupIds(WidgetTester tester, String folder) => tester
    .widget<SliverGridComics>(gridKey(folder))
    .comics
    .map((comic) => comic.id)
    .toList();

/// Ids of the single flat favorites grid.
List<String> flatIds(WidgetTester tester) => tester
    .widget<SliverGridComics>(find.byType(SliverGridComics))
    .comics
    .map((comic) => comic.id)
    .toList();

Select _selectFor(WidgetTester tester, String title) => tester.widget<Select>(
  find.descendant(
    of: find.widgetWithText(ListTile, title),
    matching: find.byType(Select),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  group('favoriteFolderGroups', () {
    test('repeats a comic in every folder and dedupes within a folder', () {
      final shared = _comic('shared', ['Alpha']);
      final groups = favoriteFolderGroups([
        FavoriteItemWithFolderInfo(shared, 'Folder A'),
        FavoriteItemWithFolderInfo(_comic('a1', ['Alpha']), 'Folder A'),
        FavoriteItemWithFolderInfo(shared, 'Folder A'),
        FavoriteItemWithFolderInfo(shared, 'Folder B'),
        FavoriteItemWithFolderInfo(_comic('b1', ['Beta']), 'Folder B'),
      ]);

      expect(groups.map((group) => group.folder), ['Folder A', 'Folder B']);
      expect(groups[0].items.map((item) => item.id), ['shared', 'a1']);
      expect(groups[1].items.map((item) => item.id), ['shared', 'b1']);
    });

    test('follows the folder order and appends unknown folders', () {
      final groups = favoriteFolderGroups(
        [
          FavoriteItemWithFolderInfo(_comic('b', ['Alpha']), 'Folder B'),
          FavoriteItemWithFolderInfo(_comic('x', ['Alpha']), 'Folder X'),
          FavoriteItemWithFolderInfo(_comic('a', ['Alpha']), 'Folder A'),
        ],
        folderOrder: ['Folder A', 'Folder B'],
      );

      expect(groups.map((group) => group.folder), [
        'Folder A',
        'Folder B',
        'Folder X',
      ]);
    });
  });

  testWidgets(
    'all folder groups an author filter by favorite folder and keeps the view '
    'flat without one',
    (tester) async {
      final harness = await _Harness.prepare(tester);
      addTearDown(() => harness.dispose(tester));

      // Without an author filter the all folder keeps its ordinary flat grid.
      await harness.pump(tester);
      expect(harness.folder.value, localAllFolderLabel);
      expect(find.byType(FavoriteFolderGroupHeader), findsNothing);
      expect(find.byType(SliverGridComics), findsOneWidget);
      expect(flatIds(tester), ['shared', 'a1', 'b1', 'c1']);
      // The all folder's creator options come from every folder's members.
      expect(find.widgetWithText(FilterChip, 'Alpha'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Beta'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Gamma'), findsOneWidget);
      // `authorManual` cannot be picked while every folder is shown.
      expect(
        _selectFor(tester, 'Sort').values,
        isNot(contains('Author shelves')),
      );

      // Selecting the creator groups the matches per folder.
      await tester.tap(find.widgetWithText(FilterChip, 'Alpha'));
      await harness.settle(tester);
      expect(find.byType(FavoriteFolderGroupHeader), findsNWidgets(2));
      expect(tester.widget<Text>(nameKey('Folder A')).data, 'Folder A');
      expect(tester.widget<Text>(nameKey('Folder B')).data, 'Folder B');
      expect(countText(tester, 'Folder A'), '2');
      expect(countText(tester, 'Folder B'), '1');
      expect(
        tester.getRect(headerKey('Folder A')).top,
        lessThan(tester.getRect(headerKey('Folder B')).top),
      );
      // The aliased author matches under its canonical name.
      expect(groupIds(tester, 'Folder A'), ['shared', 'a1']);
      // A comic stored in both folders shows up in each of them.
      expect(groupIds(tester, 'Folder B'), ['shared']);
      expect(find.byType(ComicTile), findsNWidgets(3));
      expect(find.text('shared'), findsNWidgets(2));

      // A second creator widens both groups instead of replacing the filter.
      await tester.tap(find.widgetWithText(FilterChip, 'Beta'));
      await harness.settle(tester);
      expect(countText(tester, 'Folder A'), '2');
      expect(countText(tester, 'Folder B'), '2');
      expect(groupIds(tester, 'Folder B'), ['shared', 'b1']);
      expect(appdata.implicitData['local_favorites_author_filter'], [
        'Alpha',
        'Beta',
      ]);

      // Entering one group's folder keeps the author filter: Folder B also
      // holds a creator nobody filtered for, and it stays out.
      await tester.tap(headerKey('Folder B'));
      await harness.settle(tester);
      expect(harness.folder.value, 'Folder B');
      expect(find.byType(FavoriteFolderGroupHeader), findsNothing);
      expect(find.byType(AuthorGroupHeader), findsNothing);
      expect(flatIds(tester), ['shared', 'b1']);
      expect(find.widgetWithText(Chip, 'Alpha'), findsOneWidget);
      expect(find.widgetWithText(Chip, 'Beta'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Alpha'), findsOneWidget);
      expect(appdata.implicitData['local_favorites_author_filter'], [
        'Alpha',
        'Beta',
      ]);

      // Back in the all folder, clearing the creators restores the ordinary
      // view; nothing is grouped by folder or author any more.
      harness.folder.value = localAllFolderLabel;
      await harness.settle(tester);
      expect(find.byType(FavoriteFolderGroupHeader), findsNWidgets(2));
      await tester.tap(find.widgetWithText(FilterChip, 'Alpha'));
      await harness.settle(tester);
      expect(countText(tester, 'Folder B'), '1');
      await tester.tap(find.widgetWithText(FilterChip, 'Beta'));
      await harness.settle(tester);
      expect(appdata.implicitData['local_favorites_author_filter'], isEmpty);
      expect(find.byType(FavoriteFolderGroupHeader), findsNothing);
      expect(find.byType(SliverGridComics), findsOneWidget);
      expect(flatIds(tester), ['shared', 'a1', 'b1', 'c1']);
      expect(harness.manager.getFolderComics('Folder A').length, 2);
      expect(harness.manager.getFolderComics('Folder B').length, 3);

      // The groups keep listening: a favorite change refreshes the counts.
      await tester.tap(find.widgetWithText(FilterChip, 'Alpha'));
      await harness.settle(tester);
      expect(countText(tester, 'Folder B'), '1');
      await tester.runAsync(
        () => harness.manager.addComic('Folder B', _comic('b2', ['Alpha'])),
      );
      await harness.settle(tester);
      expect(countText(tester, 'Folder B'), '2');
      expect(groupIds(tester, 'Folder B'), ['shared', 'b2']);

      // Selection follows the comic's identity across every group it is in.
      await tester.tapAt(
        tester.getCenter(find.text('shared').first),
        buttons: kSecondaryMouseButton,
      );
      await harness.settle(tester);
      await tester.tap(find.text('Select').last);
      await harness.settle(tester);
      expect(find.text('Selected 1 comics'), findsOneWidget);
      expect(
        tester
            .widgetList<ComicTile>(find.byType(ComicTile))
            .where((tile) => tile.selected)
            .length,
        2,
      );
      await tester.tap(find.widgetWithIcon(IconButton, Icons.close));
      await harness.settle(tester);
      expect(find.text('Selected 1 comics'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'an author without a match leaves the all folder group view empty',
    (tester) async {
      final harness = await _Harness.prepare(tester, authors: ['Nobody']);
      addTearDown(() => harness.dispose(tester));
      await harness.pump(tester);

      // The selected creator stays visible even though no member matches it.
      expect(find.widgetWithText(FilterChip, 'Nobody'), findsOneWidget);
      expect(find.byType(FavoriteFolderGroupHeader), findsNothing);
      expect(find.byType(ComicTile), findsNothing);
      expect(find.byType(SliverGridComics), findsNothing);
      expect(find.widgetWithText(Chip, 'Nobody'), findsOneWidget);

      // Clearing the filter brings every folder back into the flat view.
      await tester.tap(find.widgetWithText(FilterChip, 'Nobody'));
      await harness.settle(tester);
      expect(find.byType(FavoriteFolderGroupHeader), findsNothing);
      expect(flatIds(tester), ['shared', 'a1', 'b1', 'c1']);
      expect(tester.takeException(), isNull);
    },
  );
}

/// One all-folder page over two folders that share a comic and use an author
/// alias, wired like [FavoritesPage]: the host owns the folder and the page is
/// keyed per folder, so switching one rebuilds the page.
class _Harness {
  _Harness._({
    required this.root,
    required this.manager,
    required this.folder,
    required this.oldPath,
    required this.oldCache,
    required this.oldImplicit,
    required this.oldSettings,
  });

  final Directory root;
  final LocalFavoritesManager manager;
  final ValueNotifier<String> folder;
  final String oldPath;
  final String oldCache;
  final Map<String, dynamic> oldImplicit;
  final Map<String, dynamic> oldSettings;

  static Future<_Harness> prepare(
    WidgetTester tester, {
    List<String> authors = const [],
  }) async {
    final root = Directory.systemTemp.createTempSync('all-folder-authors-');
    final oldPath = App.dataPath;
    final oldCache = App.cachePath;
    final oldImplicit = appdata.implicitData;
    final oldSettings = Map<String, dynamic>.from(
      appdata.toJson()['settings'] as Map,
    );
    App.dataPath = App.cachePath = root.path;
    appdata.implicitData = {
      'local_favorites_read_filter': 'All',
      'local_favorites_author_expanded': true,
      'local_favorites_tag_expanded': true,
      'local_favorites_author_filter': authors,
      'local_favorites_author_aliases': {'AlphaAlias': 'Alpha'},
    };
    appdata.settings['language'] = 'en-US';
    appdata.settings['autoAddLanguageFilter'] = 'none';
    appdata.settings['blockedWords'] = <String>[];
    appdata.settings['favoritesFilterPanelOpen'] = true;
    appdata.settings['favoritesFilterPanelWidth'] = 320;
    appdata.settings['favoritesDensity'] = 'comfortable';
    tester.view.physicalSize = const Size(1280, 1200);
    tester.view.devicePixelRatio = 1;
    final manager = LocalFavoritesManager.independent();
    await tester.runAsync(() async {
      await manager.init();
      await manager.createFolder('Folder A');
      await manager.createFolder('Folder B');
      await manager.addComic('Folder A', _comic('shared', ['Alpha']));
      await manager.addComic('Folder A', _comic('a1', ['AlphaAlias']));
      await manager.addComic('Folder B', _comic('shared', ['Alpha']));
      await manager.addComic('Folder B', _comic('b1', ['Beta']));
      await manager.addComic('Folder B', _comic('c1', ['Gamma']));
    });
    return _Harness._(
      root: root,
      manager: manager,
      folder: ValueNotifier(localAllFolderLabel),
      oldPath: oldPath,
      oldCache: oldCache,
      oldImplicit: oldImplicit,
      oldSettings: oldSettings,
    );
  }

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      FavoritesScope(
        manager: manager,
        child: HistoryScope(
          manager: _History(),
          child: MaterialApp(
            home: Scaffold(
              body: ValueListenableBuilder<String>(
                valueListenable: folder,
                builder: (context, visible, _) => LocalFavoritesPage(
                  key: PageStorageKey('local_$visible'),
                  folder: visible,
                  showFolders: () {},
                  onFolderSelected: (network, folder) {
                    if (folder != null) this.folder.value = folder;
                  },
                  updateFolderList: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await settleSidebarWork(
      tester,
      () => AppDataOperations.instance.run(() {}),
    );
    await tester.pumpAndSettle();
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
    await settleSidebarWork(tester, () async {
      await appdata.writeImplicitData();
      await manager.closeAndWait();
    });
    folder.dispose();
    appdata.implicitData = oldImplicit;
    oldSettings.forEach((key, value) => appdata.settings[key] = value);
    App.dataPath = oldPath;
    App.cachePath = oldCache;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    root.deleteSync(recursive: true);
  }
}
