import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/features/favorites/author_shelf.dart';
import 'package:venera_next/features/favorites/favorite_models.dart';
import 'package:venera_next/features/favorites/favorites_manager.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/app_data_operations.dart';
import 'package:venera_next/foundation/comic_type.dart';
import '../../components/sidebar_presentation_test.dart' show settleSidebarWork;

Finder gridKey(String folder, String? author) => find.byKey(
  ValueKey<(String, String, String?)>(('author-shelf-grid', folder, author)),
);

List<String> titles(WidgetTester tester, String? author) => tester
    .widgetList<ComicTile>(
      find.descendant(
        of: gridKey('Shelf', author),
        matching: find.byType(ComicTile),
      ),
    )
    .map((tile) => tile.comic.title)
    .toList();

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;
  testWidgets('shared works render once in every author group', (tester) async {
    final root = Directory.systemTemp.createTempSync('author-view-shared-');
    final oldPath = App.dataPath, oldCache = App.cachePath;
    final oldImplicit = appdata.implicitData;
    final oldSettings = Map<String, dynamic>.from(
      appdata.toJson()['settings'] as Map,
    );
    App.dataPath = App.cachePath = root.path;
    appdata.implicitData = {};
    appdata.settings['language'] = 'en-US';
    appdata.settings['blockedWords'] = <String>[];
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1;
    final manager = LocalFavoritesManager.independent();
    await tester.runAsync(() async {
      await manager.init();
      await manager.createFolder('Shelf');
      for (final id in ['C1', 'C2']) {
        await manager.addComic(
          'Shelf',
          FavoriteItem(
            id: id,
            name: id,
            coverPath: '',
            author: '',
            type: ComicType(0),
            tags: const ['author:Alpha', 'author:Beta'],
          ),
        );
      }
      await manager.addComic(
        'Shelf',
        FavoriteItem(
          id: 'solo',
          name: 'solo',
          coverPath: '',
          author: '',
          type: ComicType(0),
          tags: const ['author:Alpha'],
        ),
      );
      await manager.addComic(
        'Shelf',
        FavoriteItem(
          id: 'unknown',
          name: 'unknown',
          coverPath: '',
          author: '',
          type: ComicType(0),
          tags: const [],
        ),
      );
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
    Widget tree(List<FavoriteItem> visible, Map<String, String> aliases) =>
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
                    comics: visible,
                    aliases: aliases,
                    isCurrent: () => true,
                  ),
                ],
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

    await tester.pumpWidget(tree(members, const {}));
    await settle();
    // The same identity is deduplicated inside a group and repeated across
    // the groups it belongs to.
    expect(titles(tester, 'Alpha'), ['C1', 'C2', 'solo']);
    expect(titles(tester, 'Beta'), ['C1', 'C2']);
    expect(titles(tester, null), ['unknown']);
    expect(find.byType(AuthorGroupHeader), findsNWidgets(3));
    // Groups never reorder or rewrite the folder itself.
    expect(manager.getFolderComics('Shelf').map((item) => item.id), [
      'C1',
      'C2',
      'solo',
      'unknown',
    ]);
    expect(manager.authorShelfOrders('Shelf'), isEmpty);

    // An alias merges the source author into the canonical group.
    await tester.pumpWidget(tree(members, const {'Alpha': 'Beta'}));
    await settle();
    expect(find.byType(AuthorGroupHeader), findsNWidgets(2));
    expect(titles(tester, 'Beta'), ['C1', 'C2', 'solo']);
    expect(titles(tester, null), ['unknown']);

    // A comic hidden by the caller's filter leaves every group.
    await tester.pumpWidget(
      tree(members.where((item) => item.id != 'C1').toList(), const {}),
    );
    await settle();
    expect(titles(tester, 'Alpha'), ['C2', 'solo']);
    expect(titles(tester, 'Beta'), ['C2']);
    expect(tester.takeException(), isNull);
  });
}
