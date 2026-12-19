import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/features/favorites/author_shelf.dart';
import 'package:venera_next/features/favorites/author_shelf_model.dart';
import 'package:venera_next/features/favorites/favorite_models.dart';
import 'package:venera_next/features/favorites/favorites_manager.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/app_data_operations.dart';
import 'package:venera_next/foundation/comic_type.dart';
import '../../components/sidebar_presentation_test.dart' show settleSidebarWork;

Finder headerKey(String folder, String? author) => find.byKey(
  ValueKey<(String, String, String?)>(('author-shelf-header', folder, author)),
);

Finder countKey(String folder, String? author) => find.byKey(
  ValueKey<(String, String, String?)>(('author-shelf-count', folder, author)),
);

Finder gridKey(String folder, String? author) => find.byKey(
  ValueKey<(String, String, String?)>(('author-shelf-grid', folder, author)),
);

Finder countText(String folder, String? author) =>
    find.descendant(of: countKey(folder, author), matching: find.byType(Text));

/// Number of cards sharing the first rendered row of one author grid.
int firstRowCount(WidgetTester tester, Finder tiles) {
  final rects = [
    for (final tile in tester.widgetList<ComicTile>(tiles))
      tester.getRect(find.byWidget(tile)),
  ];
  final top = rects.map((rect) => rect.top).reduce(math.min);
  return rects.where((rect) => (rect.top - top).abs() < .01).length;
}

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;
  for (final width in [390.0, 1280.0]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'author groups width=$width $brightness stack header over an ordinary grid',
        (tester) async {
          final root = Directory.systemTemp.createTempSync(
            'author-view-layout-',
          );
          final oldPath = App.dataPath;
          final oldCache = App.cachePath;
          final oldImplicit = appdata.implicitData;
          final oldSettings = Map<String, dynamic>.from(
            appdata.toJson()['settings'] as Map,
          );
          App.dataPath = App.cachePath = root.path;
          appdata.implicitData = {};
          appdata.settings['language'] = 'en-US';
          appdata.settings['blockedWords'] = <String>[];
          appdata.settings['favoritesDensity'] = 'comfortable';
          tester.view.physicalSize = Size(width, 2000);
          tester.view.devicePixelRatio = 1;
          final manager = LocalFavoritesManager.independent();
          await tester.runAsync(() async {
            await manager.init();
            await manager.createFolder('Shelf');
            for (var i = 0; i < 5; i++) {
              await manager.addComic(
                'Shelf',
                FavoriteItem(
                  id: '$i',
                  name: 'Long comic title $i repeated long title',
                  coverPath: '',
                  author: 'Very long author name repeated long author name',
                  type: ComicType(0),
                  tags: const ['author:Alpha'],
                ),
              );
            }
            await manager.addComic(
              'Shelf',
              FavoriteItem(
                id: 'unknown',
                name: 'Unknown author work',
                coverPath: '',
                author: '',
                type: ComicType(0),
                tags: const [],
              ),
            );
          });
          var columns = 4;
          configureComicWidgets(
            favoriteDisplayStateResolver: () => ComicFavoriteDisplayState(
              isGallery: true,
              galleryColumns: columns,
            ),
          );
          addTearDown(() async {
            await tester.pumpWidget(const SizedBox());
            await settleSidebarWork(tester, () async {
              await appdata.writeImplicitData();
              await manager.closeAndWait();
            });
            configureComicWidgets();
            appdata.implicitData = oldImplicit;
            oldSettings.forEach((key, value) => appdata.settings[key] = value);
            App.dataPath = oldPath;
            App.cachePath = oldCache;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            root.deleteSync(recursive: true);
          });
          final members = manager.getFolderComics('Shelf');
          await tester.pumpWidget(
            FavoritesScope(
              manager: manager,
              child: MaterialApp(
                theme: ThemeData(brightness: brightness),
                home: MediaQuery(
                  data: MediaQueryData(size: Size(width, 2000)),
                  child: Scaffold(
                    body: CustomScrollView(
                      slivers: [
                        FavoriteFolderComics(
                          folder: 'Shelf',
                          shelves: true,
                          members: members,
                          comics: members,
                          aliases: const {},
                          isCurrent: () => true,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          Future<void> settle() async {
            await tester.pumpAndSettle();
            await settleSidebarWork(
              tester,
              () => AppDataOperations.instance.run(() {}),
            );
            await tester.pumpAndSettle();
          }

          await settle();

          // Groups follow the shared author projection: named authors first,
          // the unknown-author group last.
          final groups = authorShelves(members);
          expect(groups.map((group) => group.author), ['Alpha', null]);
          expect(find.byType(AuthorGroupHeader), findsNWidgets(2));

          // The header is one row above its own grid, never beside it.
          final alphaHeader = tester.getRect(headerKey('Shelf', 'Alpha'));
          final alphaCount = tester.getRect(countKey('Shelf', 'Alpha'));
          final alphaTiles = find.descendant(
            of: gridKey('Shelf', 'Alpha'),
            matching: find.byType(ComicTile),
          );
          expect(alphaTiles, findsNWidgets(5));
          expect(alphaCount.right, closeTo(alphaHeader.right, .01));
          expect(alphaCount.top, greaterThanOrEqualTo(alphaHeader.top));
          expect(alphaCount.bottom, lessThanOrEqualTo(alphaHeader.bottom));
          expect(
            tester.getRect(alphaTiles.first).top,
            greaterThanOrEqualTo(alphaHeader.bottom),
          );
          expect(
            tester.widget<Text>(countText('Shelf', 'Alpha')).data,
            '${groups.first.items.length}',
          );
          expect(
            tester.widget<Text>(countText('Shelf', null)).data,
            '${groups.last.items.length}',
          );
          expect(
            tester.getRect(headerKey('Shelf', null)).top,
            greaterThan(tester.getRect(alphaTiles.last).bottom),
          );

          // No horizontal strip, no size transition and no collapse control.
          expect(
            find.descendant(
              of: find.byType(FavoriteFolderComics),
              matching: find.byType(Scrollable),
            ),
            findsNothing,
          );
          expect(find.byType(SingleChildScrollView), findsNothing);
          expect(find.byType(AnimatedSize), findsNothing);
          expect(find.byType(IconButton), findsNothing);
          expect(find.byTooltip('Collapse author shelf'), findsNothing);

          // The grid keeps the shared favorite column setting.
          expect(firstRowCount(tester, alphaTiles), columns);
          columns = 3;
          appdata.settings['favoritesGalleryColumns'] = 3;
          await settle();
          expect(
            firstRowCount(
              tester,
              find.descendant(
                of: gridKey('Shelf', 'Alpha'),
                matching: find.byType(ComicTile),
              ),
            ),
            columns,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('author groups never write stored shelf state or order', (
    tester,
  ) async {
    final root = Directory.systemTemp.createTempSync('author-view-nowrite-');
    final oldPath = App.dataPath;
    final oldCache = App.cachePath;
    final oldImplicit = appdata.implicitData;
    final oldSettings = Map<String, dynamic>.from(
      appdata.toJson()['settings'] as Map,
    );
    App.dataPath = App.cachePath = root.path;
    appdata.implicitData = {};
    appdata.settings['language'] = 'en-US';
    appdata.settings['blockedWords'] = <String>[];
    tester.view.physicalSize = const Size(1280, 2000);
    tester.view.devicePixelRatio = 1;
    final manager = LocalFavoritesManager.independent();
    await tester.runAsync(() async {
      await manager.init();
      await manager.createFolder('Shelf');
      for (final id in ['a', 'b']) {
        await manager.addComic(
          'Shelf',
          FavoriteItem(
            id: id,
            name: id,
            coverPath: '',
            author: 'Alpha',
            type: ComicType(0),
            tags: const ['author:Alpha'],
          ),
        );
      }
    });
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await settleSidebarWork(tester, () async {
        await appdata.writeImplicitData();
        await manager.closeAndWait();
      });
      appdata.implicitData = oldImplicit;
      oldSettings.forEach((key, value) => appdata.settings[key] = value);
      App.dataPath = oldPath;
      App.cachePath = oldCache;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      root.deleteSync(recursive: true);
    });
    final members = manager.getFolderComics('Shelf');
    var taps = 0;
    await tester.pumpWidget(
      FavoritesScope(
        manager: manager,
        child: MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                FavoriteFolderComics(
                  folder: 'Shelf',
                  shelves: true,
                  members: members,
                  comics: members,
                  aliases: const {},
                  isCurrent: () => true,
                  onTap: (_, _) => taps++,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await settleSidebarWork(
      tester,
      () => AppDataOperations.instance.run(() {}),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('a'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    final db = sqlite3.open(manager.databasePath);
    addTearDown(db.dispose);
    for (final table in [
      'favorite_author_shelf_order',
      'favorite_author_shelf_states',
    ]) {
      expect(db.select('SELECT * FROM $table;'), isEmpty, reason: table);
    }
    expect(manager.authorShelfOrders('Shelf'), isEmpty);
    expect(manager.getFolderComics('Shelf').map((item) => item.id), ['a', 'b']);
    expect(tester.takeException(), isNull);
  });
}
