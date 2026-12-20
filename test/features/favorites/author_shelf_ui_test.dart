import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/features/favorites/author_shelf.dart';
import 'package:venera_next/features/favorites/favorite_models.dart';
import 'package:venera_next/features/favorites/favorite_order.dart';
import 'package:venera_next/features/favorites/favorites_manager.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/favorites/local_favorites_page.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/features/comic_details/comic_details.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/app_data_operations.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/comic_type.dart';
import 'package:venera_next/foundation/app_page_route.dart';
import 'package:venera_next/routing/app_navigation.dart';
import '../../support/creator_search_source.dart';
import '../../support/comic_card_actions.dart';
import '../../components/sidebar_presentation_test.dart' show settleSidebarWork;

class _History extends Fake implements HistoryManager {
  @override
  History? find(String id, ComicType type) => null;
}

class _Routes extends NavigatorObserver {
  final pushes = <Route<dynamic>>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      pushes.add(route);
}

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;
  testWidgets('authorManual renders vertical author groups on the page', (
    tester,
  ) async {
    final root = Directory.systemTemp.createTempSync('author-view-page-');
    final oldPath = App.dataPath;
    final oldCache = App.cachePath;
    final oldImplicit = appdata.implicitData;
    final oldSettings = Map<String, dynamic>.from(
      appdata.toJson()['settings'] as Map,
    );
    final oldNavigator = appNavigation.mainNavigatorKey;
    App.dataPath = App.cachePath = root.path;
    appdata.implicitData = {};
    appdata.settings['language'] = 'en-US';
    appdata.settings['autoAddLanguageFilter'] = 'none';
    appdata.settings['blockedWords'] = <String>[];
    appdata.settings['favoritesFilterPanelOpen'] = true;
    appdata.settings['favoritesDensity'] = 'comfortable';
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    final sources = [CreatorSearchSource('a'), CreatorSearchSource('b')];
    configureComicSourceRegistry(
      all: () => sources,
      find: (key) => sources.where((e) => e.key == key).firstOrNull,
      fromIntKey: (_) => null,
      isEmpty: () => false,
    );
    final manager = LocalFavoritesManager.independent();
    await tester.runAsync(() async {
      await manager.init();
      await manager.createFolder('Shelf');
      await manager.addComic(
        'Shelf',
        FavoriteItem(
          id: 'shared',
          name: 'Shared work',
          coverPath: '',
          author: 'Uploader',
          type: ComicType(0),
          tags: const ['author:Alpha', 'author:Beta'],
        ),
      );
      await manager.addComic(
        'Shelf',
        FavoriteItem(
          id: 'unknown',
          name: 'Unknown work',
          coverPath: '',
          author: '',
          type: ComicType(0),
          tags: const [],
        ),
      );
      await manager.setOrderScopeMode(
        const FavoriteOrderScope.folder('Shelf'),
        'authorManual',
      );
    });
    final routes = _Routes();
    appNavigation.mainNavigatorKey = appNavigation.rootNavigatorKey;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await settleSidebarWork(tester, () async {
        await appdata.writeImplicitData();
        await manager.closeAndWait();
      });
      configureComicSourceRegistry(
        all: () => [],
        find: (_) => null,
        fromIntKey: (_) => null,
        isEmpty: () => true,
      );
      appNavigation.mainNavigatorKey = oldNavigator;
      appdata.implicitData = oldImplicit;
      oldSettings.forEach((key, value) => appdata.settings[key] = value);
      App.dataPath = oldPath;
      App.cachePath = oldCache;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      root.deleteSync(recursive: true);
    });
    await tester.pumpWidget(
      FavoritesScope(
        manager: manager,
        child: HistoryScope(
          manager: _History(),
          child: MaterialApp(
            navigatorKey: appNavigation.rootNavigatorKey,
            navigatorObservers: [routes],
            home: Scaffold(
              body: LocalFavoritesPage(
                folder: 'Shelf',
                showFolders: () {},
                onFolderSelected: (_, _) {},
                updateFolderList: () {},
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
    Finder header(String? author) => find.byKey(
      ValueKey<(String, String, String?)>((
        'author-shelf-header',
        'Shelf',
        author,
      )),
    );
    // One header per group, the unknown author last.
    expect(header('Alpha'), findsOneWidget);
    expect(header('Beta'), findsOneWidget);
    expect(header(null), findsOneWidget);
    expect(
      tester.getRect(header(null)).top,
      greaterThan(tester.getRect(header('Beta')).top),
    );
    expect(find.byType(AuthorGroupHeader), findsNWidgets(3));
    // A shared work belongs to both of its author groups, once each.
    expect(find.byType(ComicTile), findsNWidgets(3));
    expect(find.text('Shared work'), findsNWidgets(2));
    expect(find.text('Unnamed author'), findsOneWidget);

    // The removed interactions are really gone.
    expect(find.byTooltip('Collapse author shelf'), findsNothing);
    expect(find.byTooltip('Show author grid'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(FavoriteFolderComics),
        matching: find.byType(Scrollable),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(FavoriteFolderComics),
        matching: find.byType(SingleChildScrollView),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(FavoriteFolderComics),
        matching: find.byType(AnimatedSize),
      ),
      findsNothing,
    );
    expect(find.byTooltip('Reorder within author'), findsNothing);
    expect(find.byTooltip('Drag selected comics to tabs'), findsNothing);
    // Platform names stay in the creator filter, never in an author header.
    expect(find.text('Creator platform names'), findsNothing);
    expect(sources.every((source) => source.requests.isEmpty), isTrue);

    // Multi-select through the ordinary card menu, then the checkbox of the
    // same identity in the other group.
    await tester.tapAt(
      tester.getCenter(find.text('Shared work').first),
      buttons: kSecondaryMouseButton,
    );
    await settle();
    await tester.tap(find.text('Select').last);
    await settle();
    expect(find.text('Selected 1 comics'), findsOneWidget);
    await toggleComicCheckbox(
      tester,
      find.ancestor(
        of: find.text('Shared work').last,
        matching: find.byType(ComicTile),
      ),
    );
    await settle();
    expect(find.text('Selected 1 comics'), findsNothing);
    expect(routes.pushes.where((route) => route is! PopupRoute), hasLength(1));

    // A plain click still opens the configured destination.
    appdata.settings['onClickFavorite'] = 'viewDetail';
    await settle();
    await tester.tap(find.text('Shared work').first);
    expect(routes.pushes.where((route) => route is! PopupRoute), hasLength(2));
    final route = routes.pushes.last as AppPageRoute;
    expect(
      route.builder(tester.element(find.text('Shared work').first)),
      isA<ComicPage>(),
    );
    appNavigation.rootNavigatorKey.currentState!.pop();
    await settle();

    // Nothing in the view writes per-author shelf state or order.
    expect(manager.authorShelfOrders('Shelf'), isEmpty);
    expect(manager.shelfState('Shelf', 'Alpha').name, 'normal');
    expect(manager.getFolderComics('Shelf').map((item) => item.id), [
      'shared',
      'unknown',
    ]);
    expect(sources.every((source) => source.requests.isEmpty), isTrue);
    expect(tester.takeException(), isNull);
  });
}
