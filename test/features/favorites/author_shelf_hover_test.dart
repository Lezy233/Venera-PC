import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/features/favorites/author_shelf.dart';
import 'package:venera_next/features/favorites/favorite_models.dart';
import 'package:venera_next/features/favorites/favorites_manager.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/comic_type.dart';
import 'package:venera_next/routing/app_navigation.dart';
import '../../components/sidebar_presentation_test.dart' show settleSidebarWork;

class _Routes extends NavigatorObserver {
  int count = 0;
  int menus = 0;
  @override
  void didPush(Route route, Route? previousRoute) {
    count++;
    if (route is PopupRoute) menus++;
  }
}

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;
  for (final brightness in Brightness.values) {
    for (final gallery in [false, true]) {
      testWidgets(
        'author group cards hover ${brightness.name} ${gallery ? "gallery" : "detailed"}',
        (tester) async {
          final root = Directory.systemTemp.createTempSync(
            'author-view-hover-',
          );
          final oldPath = App.dataPath,
              oldCache = App.cachePath,
              oldImplicit = appdata.implicitData;
          final oldSettings = Map<String, dynamic>.from(
            appdata.toJson()['settings'] as Map,
          );
          final oldNavigator = appNavigation.mainNavigatorKey;
          App.dataPath = App.cachePath = root.path;
          appdata.implicitData = {};
          appdata.settings['language'] = 'en-US';
          appdata.settings['blockedWords'] = <String>[];
          appdata.settings['favoritesDensity'] = 'comfortable';
          tester.view.physicalSize = const Size(1280, 1600);
          tester.view.devicePixelRatio = 1;
          configureComicWidgets(
            favoriteDisplayStateResolver: () => ComicFavoriteDisplayState(
              isGallery: gallery,
              galleryColumns: 4,
            ),
          );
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
          });
          final routes = _Routes(), boundary = GlobalKey();
          appNavigation.mainNavigatorKey = appNavigation.rootNavigatorKey;
          var selected = false, reduced = false;
          late StateSetter rebuild;
          var primary = 0;
          final members = manager.getFolderComics('Shelf');
          addTearDown(() async {
            await tester.pumpWidget(const SizedBox());
            await settleSidebarWork(tester, () async {
              await appdata.writeImplicitData();
              await manager.closeAndWait();
            });
            configureComicWidgets();
            appNavigation.mainNavigatorKey = oldNavigator;
            appdata.implicitData = oldImplicit;
            oldSettings.forEach((k, v) => appdata.settings[k] = v);
            App.dataPath = oldPath;
            App.cachePath = oldCache;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            root.deleteSync(recursive: true);
          });
          await tester.pumpWidget(
            RepaintBoundary(
              key: boundary,
              child: FavoritesScope(
                manager: manager,
                child: MaterialApp(
                  navigatorKey: appNavigation.rootNavigatorKey,
                  navigatorObservers: [routes],
                  theme: ThemeData(brightness: brightness),
                  home: StatefulBuilder(
                    builder: (context, setState) {
                      rebuild = setState;
                      return MediaQuery(
                        data: MediaQuery.of(
                          context,
                        ).copyWith(disableAnimations: reduced),
                        child: Scaffold(
                          body: Column(
                            children: [
                              SizedBox(
                                width: 320,
                                height: 200,
                                child: ComicTile(
                                  key: const ValueKey('ordinary-control'),
                                  comic: members.first,
                                  displayMode: gallery
                                      ? ComicTileDisplayMode.gallery
                                      : ComicTileDisplayMode.detailed,
                                  onTap: () => primary++,
                                ),
                              ),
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
                                      selections: selected
                                          ? {members.first: true}
                                          : null,
                                      onTap: (_, _) => primary++,
                                    ),
                                  ],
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
            ),
          );
          await tester.pumpAndSettle();
          Finder card(String author, String id) => find.descendant(
            of: find.byKey(
              ValueKey<(String, String, String?)>((
                'author-shelf-grid',
                'Shelf',
                author,
              )),
            ),
            matching: find.byWidgetPredicate(
              (widget) => widget is ComicTile && widget.comic.id == id,
            ),
          );
          final current = card('Alpha', 'C1'),
              neighbor = card('Alpha', 'C2'),
              shared = card('Beta', 'C1');
          expect(current, findsOneWidget);
          expect(shared, findsOneWidget);
          final geometry = tester.getRect(current);
          Offset sample(Finder finder) {
            final rect = tester.getRect(finder);
            return Offset(rect.left + 2, rect.center.dy);
          }

          Future<int> pixel(Finder finder) async {
            final point = sample(finder);
            final render =
                boundary.currentContext!.findRenderObject()
                    as RenderRepaintBoundary;
            return (await tester.runAsync(() async {
              final frame = await render.toImage(pixelRatio: 1);
              final data = await frame.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              );
              final offset =
                  (point.dy.floor() * frame.width + point.dx.floor()) * 4;
              final bytes = data!.buffer.asUint8List();
              final rgba =
                  (bytes[offset] << 24) |
                  (bytes[offset + 1] << 16) |
                  (bytes[offset + 2] << 8) |
                  bytes[offset + 3];
              frame.dispose();
              return rgba;
            }))!;
          }

          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: const Offset(1270, 1590));
          await tester.pumpAndSettle();
          Future<void> move(Offset point) async {
            await mouse.moveTo(point);
            await tester.pumpAndSettle();
          }

          const outside = Offset(1270, 1590);
          final control = find.byKey(const ValueKey('ordinary-control'));
          final controlBefore = await pixel(control);
          await move(tester.getCenter(control));
          final controlHover = await pixel(control);
          expect(
            controlHover,
            isNot(controlBefore),
            reason: 'an ordinary ComicTile must visibly hover',
          );
          await move(outside);
          final before = await pixel(current),
              neighborBefore = await pixel(neighbor),
              sharedBefore = await pixel(shared);
          final title = find.descendant(of: current, matching: find.text('C1'));
          await move(tester.getCenter(title));
          expect(
            await pixel(current),
            isNot(before),
            reason: 'a card inside an author group must hover',
          );
          expect(await pixel(neighbor), neighborBefore);
          expect(await pixel(shared), sharedBefore);
          for (final point in [
            Offset(geometry.left + 25, geometry.top + 30),
            sample(current),
          ]) {
            await move(outside);
            expect(await pixel(current), before);
            await move(point);
            expect(await pixel(current), isNot(before));
          }
          await move(
            tester.getCenter(
              find.descendant(of: neighbor, matching: find.text('C2')),
            ),
          );
          expect(await pixel(current), before);
          expect(await pixel(neighbor), isNot(neighborBefore));
          await move(outside);
          expect(await pixel(neighbor), neighborBefore);

          // A selected card paints its own selected surface and keeps its
          // ordinary selection checkbox.
          rebuild(() => selected = true);
          await tester.pumpAndSettle();
          expect(selected, isTrue);
          expect(await pixel(current), isNot(before));
          expect(
            find.descendant(of: current, matching: find.byType(Checkbox)),
            findsOneWidget,
          );
          await move(tester.getCenter(title));
          await move(outside);
          expect(await pixel(current), isNot(before));
          rebuild(() => selected = false);
          await tester.pumpAndSettle();
          expect(await pixel(current), before);

          // Reduced motion keeps the same visible hover response.
          rebuild(() => reduced = true);
          await tester.pumpAndSettle();
          await move(tester.getCenter(title));
          expect(await pixel(current), isNot(before));
          await move(outside);
          expect(await pixel(current), before);
          expect(tester.getRect(current), geometry);
          expect(routes.count, 1);
          expect(primary, 0);

          // The right-click menu of a group card keeps the ordinary hover.
          await tester.tapAt(
            tester.getCenter(current),
            buttons: kSecondaryMouseButton,
            kind: PointerDeviceKind.mouse,
          );
          await tester.pumpAndSettle();
          final row = find.ancestor(
            of: find.text('Copy Title'),
            matching: find.byType(InkWell),
          );
          expect(row, findsOneWidget);
          await move(outside);
          final idle = await pixel(row);
          await move(tester.getCenter(row));
          expect(await pixel(row), isNot(idle));
          await move(outside);
          expect(await pixel(row), idle);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(routes.menus, 1);

          // Hovering never writes author shelf state or opens anything.
          expect(manager.authorShelfOrders('Shelf'), isEmpty);
          expect(manager.shelfState('Shelf', 'Alpha').name, 'normal');
          expect(manager.getFolderComics('Shelf').map((item) => item.id), [
            'C1',
            'C2',
          ]);
          expect(primary, 0);
          await mouse.removePointer();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
