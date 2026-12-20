import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:venera_next/components/workspace_comic_drag.dart';
import 'package:venera_next/components/workspace_navigation_scope.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/features/favorites/author_shelf.dart';
import 'package:venera_next/features/favorites/favorite_models.dart';
import 'package:venera_next/features/favorites/favorites_manager.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/app_data_operations.dart';
import 'package:venera_next/foundation/comic_type.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import '../../components/sidebar_presentation_test.dart' show settleSidebarWork;

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;
  testWidgets(
    'a long press drag inside an author group never reorders or opens',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('author-view-nodrag-');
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
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      final manager = LocalFavoritesManager.independent();
      await tester.runAsync(() async {
        await manager.init();
        await manager.createFolder('Shelf');
        for (final id in ['a1', 'a2', 'a3']) {
          await manager.addComic(
            'Shelf',
            FavoriteItem(
              id: id,
              name: id,
              author: 'Alpha',
              coverPath: '',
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
      Future<void> settle() async {
        await tester.pumpAndSettle();
        await settleSidebarWork(
          tester,
          () => AppDataOperations.instance.run(() {}),
        );
        await tester.pumpAndSettle();
      }

      await settle();
      // No reorder affordance of any kind survives in the group.
      expect(find.byTooltip('Reorder within author'), findsNothing);
      expect(find.byType(LongPressDraggable<Object>), findsNothing);
      expect(find.byType(PopupMenuButton<Object>), findsNothing);

      final origin = tester.getCenter(find.text('a3'));
      final target = tester.getCenter(find.text('a1'));
      final gesture = await tester.startGesture(
        origin,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      await gesture.moveTo(target);
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.up();
      await settle();
      expect(taps, 0, reason: 'a drag must not open a comic');
      expect(manager.getFolderComics('Shelf').map((item) => item.id), [
        'a1',
        'a2',
        'a3',
      ]);
      expect(manager.authorShelfOrders('Shelf'), isEmpty);
      final db = sqlite3.open(manager.databasePath);
      addTearDown(db.dispose);
      expect(db.select('SELECT * FROM favorite_author_shelf_order;'), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cards keep the external workspace drag and drop their selection',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('author-view-extdrag-');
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
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      final manager = LocalFavoritesManager.independent();
      await tester.runAsync(() async {
        await manager.init();
        await manager.createFolder('Shelf');
        for (final id in ['a1', 'a2']) {
          await manager.addComic(
            'Shelf',
            FavoriteItem(
              id: id,
              name: id,
              author: 'Alpha',
              coverPath: '',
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
      final dropped = <WorkspaceRouteRecord>[];
      final opened = <WorkspaceRouteRecord>[];
      var selected = <Comic, bool>{};
      late StateSetter rebuild;
      await tester.pumpWidget(
        FavoritesScope(
          manager: manager,
          child: MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return WorkspaceNavigationScope(
                  openBackground: opened.add,
                  child: Scaffold(
                    body: Column(
                      children: [
                        Expanded(
                          child: CustomScrollView(
                            slivers: [
                              FavoriteFolderComics(
                                folder: 'Shelf',
                                shelves: true,
                                members: members,
                                comics: members,
                                aliases: const {},
                                isCurrent: () => true,
                                selections: selected,
                                onSelectionChanged: (comic, value) => setState(
                                  () => selected = {...selected, comic: value},
                                ),
                              ),
                            ],
                          ),
                        ),
                        DragTarget<WorkspaceComicDrag>(
                          onAcceptWithDetails: (details) =>
                              dropped.addAll(details.data.routes),
                          builder: (context, candidates, rejected) =>
                              const SizedBox(
                                key: ValueKey('external-target'),
                                width: 400,
                                height: 200,
                              ),
                        ),
                      ],
                    ),
                  ),
                );
              },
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
      // Every card keeps the ordinary workspace drag payload.
      expect(find.byType(Draggable<WorkspaceComicDrag>), findsNWidgets(2));

      Future<void> dragToTarget(Finder card) async {
        final gesture = await tester.startGesture(
          tester.getCenter(card),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await gesture.moveBy(const Offset(0, 40));
        await tester.pump();
        await gesture.moveTo(
          tester.getCenter(find.byKey(const ValueKey('external-target'))),
        );
        await tester.pump();
        await gesture.up();
        await gesture.removePointer();
        await settle();
      }

      await dragToTarget(find.byType(ComicTile).first);
      expect(dropped.map((route) => route.arguments['id']), ['a1']);
      expect(opened, isEmpty, reason: 'a drop is not a background open');
      expect(manager.getFolderComics('Shelf').map((item) => item.id), [
        'a1',
        'a2',
      ]);
      expect(manager.authorShelfOrders('Shelf'), isEmpty);

      // A multi-selection drops every selected card through the same payload.
      dropped.clear();
      rebuild(() => selected = {members.first: true, members.last: true});
      await settle();
      await dragToTarget(find.byType(ComicTile).first);
      expect(dropped.map((route) => route.arguments['id']), ['a1', 'a2']);
      expect(manager.getFolderComics('Shelf').map((item) => item.id), [
        'a1',
        'a2',
      ]);
      expect(manager.authorShelfOrders('Shelf'), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
