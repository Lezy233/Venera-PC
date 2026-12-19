import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/app_shell/main_page.dart';
import 'package:venera_next/app_shell/workspace/desktop_workspace.dart';
import 'package:venera_next/app_shell/workspace/workspace_store.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/scroll.dart';
import 'package:venera_next/components/window_frame.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/features/favorites/favorites.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/favorites/local_favorites_page.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/features/search/search_page.dart';
import 'package:venera_next/features/search/search_result_page.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/comic_type.dart';
import 'package:venera_next/foundation/opencc.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import 'package:venera_next/routing/app_navigation.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;
import '../support/comic_card_actions.dart';
import '../support/creator_search_source.dart';

/// Real workspace harness: isolated data directory, favorites fixture and a
/// mocked window_manager channel that records every platform call.
typedef _Harness = ({
  Directory root,
  List<CreatorSearchSource> sources,
  List<String> windowCalls,
});

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  setUp(() {
    // Both notifiers are process-wide; a previous test may have left one set.
    workspaceTabDragActive.value = false;
    workspaceTabPointerOver.value = false;
  });

  Future<void> settleWorkspace(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 400));
    await settleSidebarWork(tester, () => appdata.writeImplicitData());
    await tester.pumpAndSettle();
  }

  Future<_Harness> pumpWorkspace(
    WidgetTester tester, {
    List<String> sourceKeys = const [],
    int comics = 0,
  }) async {
    final root = Directory.systemTemp.createTempSync('workspace-reorder-');
    final oldPath = App.dataPath, oldCache = App.cachePath;
    final oldSettings = Map<String, dynamic>.from(
      appdata.toJson()['settings'] as Map,
    );
    final oldImplicit = Map<String, dynamic>.from(appdata.implicitData);
    App.dataPath = App.cachePath = root.path;
    appdata.settings['language'] = 'en-US';
    appdata.settings['blockedWords'] = <String>[];
    appdata.settings['favoritesDisplayMode'] = 'gallery';
    appdata.settings['favoritesDensity'] = 'comfortable';
    appdata.settings['favoritesFilterPanelOpen'] = false;
    appdata.settings['workspaceTabBarPosition'] = 'top';
    appdata.implicitData.clear();
    appdata.settings['initialPage'] = '1';
    appdata.implicitData['favoriteFolder'] = {
      'name': 'Continuity',
      'isNetwork': false,
    };
    if (sourceKeys.isNotEmpty) {
      appdata.settings['searchSources'] = sourceKeys;
      appdata.settings['defaultSearchTarget'] = sourceKeys.first;
      appdata.settings['searchSelection'] = null;
      appdata.settings['searchProfiles'] = [];
      appdata.settings['defaultSearchProfile'] = null;
      appdata.settings['autoAddLanguageFilter'] = 'none';
    }
    final sources = [
      for (final key in sourceKeys)
        CreatorSearchSource(key, displayName: 'Platform ${key.toUpperCase()}'),
    ];
    configureComicSourceRegistry(
      all: () => sources,
      find: (key) => sources.where((s) => s.key == key).firstOrNull,
      fromIntKey: (_) => null,
      isEmpty: () => sources.isEmpty,
    );
    addTearDown(
      () => configureComicSourceRegistry(
        all: () => [],
        find: (_) => null,
        fromIntKey: (_) => null,
        isEmpty: () => true,
      ),
    );
    final manager = LocalFavoritesManager.independent();
    final history = HistoryManager.create();
    final chrome = DesktopChromeController();
    final navigator = GlobalKey<NavigatorState>();
    final oldMain = appNavigation.mainNavigatorKey;
    appNavigation.mainNavigatorKey = navigator;
    configureComicWidgets(
      favoriteDisplayStateResolver: () =>
          const ComicFavoriteDisplayState(isGallery: true, galleryColumns: 4),
    );
    final windowCalls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (call) async {
        windowCalls.add(call.method);
        return false;
      },
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await settleSidebarWork(tester, () => appdata.writeImplicitData());
      await tester.runAsync(() async {
        await manager.debugWaitForHashedIdsRefresh();
        manager.close();
        history.close();
      });
      chrome.dispose();
      configureComicWidgets();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('window_manager'),
        null,
      );
      oldSettings.forEach((k, v) => appdata.settings[k] = v);
      appdata.implicitData = oldImplicit;
      appNavigation.mainNavigatorKey = oldMain;
      App.dataPath = oldPath;
      App.cachePath = oldCache;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      root.deleteSync(recursive: true);
    });
    await tester.runAsync(() async {
      await OpenCC.init();
      await manager.init();
      await history.init();
      await manager.createFolder('Continuity');
      for (var i = 0; i < comics; i++) {
        await manager.addComic(
          'Continuity',
          FavoriteItem(
            id: 'book-$i',
            name: 'Book ${i.toString().padLeft(2, '0')}',
            coverPath: '',
            author: 'Author',
            type: ComicType.local,
            tags: const [],
          ),
        );
      }
      await manager.debugWaitForHashedIdsRefresh();
    });
    await tester.pumpWidget(
      FavoritesScope(
        manager: manager,
        child: HistoryScope(
          manager: history,
          child: MaterialApp(
            navigatorKey: appNavigation.rootNavigatorKey,
            builder: (context, child) => DesktopChromeScope(
              controller: chrome,
              child: WindowFrame(child!),
            ),
            home: const MainPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('New tab'), findsOneWidget);
    return (root: root, sources: sources, windowCalls: windowCalls);
  }

  /// The global search entry lives in the left sidebar; a settings page is kept
  /// beneath it so the tab has a real page to return to.
  Future<void> openSearchEntry(WidgetTester tester) async {
    await tester.tap(find.text('Settings').hitTestable());
    await settleWorkspace(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Search').hitTestable());
    await settleWorkspace(tester);
    expect(find.byType(SearchPage), findsOneWidget);
  }

  Finder searchInput({bool hitTestable = true}) {
    final input = find.descendant(
      // The results route covers the entry page, so search again offstage.
      of: find.byType(SearchPage, skipOffstage: false),
      matching: find.byType(TextField, skipOffstage: false),
      skipOffstage: false,
    );
    return hitTestable ? input.hitTestable() : input.first;
  }

  Finder tabKey(String id) => find.descendant(
    of: find.byType(WorkspaceTabStrip),
    matching: find.byKey(ValueKey(id)),
  );

  /// Right-click must stay inert: the tab context menu is gone, so a
  /// secondary click may neither open a menu nor enter the drag state.
  Future<void> expectNoTabMenu(WidgetTester tester, String id) async {
    await tester.tap(
      tabKey(id),
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuItem), findsNothing);
    expect(find.text('Move left'), findsNothing);
    expect(find.text('Move right'), findsNothing);
    expect(workspaceTabDragActive.value, isFalse);
  }

  /// Dragging a tab is the only remaining reorder entry point.
  Future<void> dragTab(WidgetTester tester, String id, double dx) async {
    final gesture = await tester.startGesture(tester.getCenter(tabKey(id)));
    await tester.pump();
    const steps = 10;
    for (var step = 0; step < steps; step++) {
      await gesture.moveBy(Offset(dx / steps, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    // The drop animation runs first; the reorder (and its debounced snapshot
    // write) only lands once that animation completes.
    await tester.pumpAndSettle();
    await settleWorkspace(tester);
  }

  testWidgets(
    'reorder keeps each tab live state and starts no new source request',
    (tester) async {
      final harness = await pumpWorkspace(
        tester,
        sourceKeys: ['a', 'b'],
        comics: 60,
      );
      final host = tester.state<DesktopWorkspaceState>(
        find.byType(DesktopWorkspace),
      );
      final firstTabId = host.record.activeId!;

      // Tab A: a real search entry with a keyword and a non-default option,
      // then the first results page so the source fixture has a real request.
      await openSearchEntry(tester);
      final searchA = tester.state(find.byType(SearchPage));
      await tester.tap(find.text('Other'));
      await settleWorkspace(tester);
      await tester.enterText(searchInput(), 'Alpha');
      await settleWorkspace(tester);
      expect(tester.widget<TextField>(searchInput()).controller!.text, 'Alpha');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settleWorkspace(tester);
      expect(find.byType(SearchResultPage), findsOneWidget);
      expect(
        harness.sources[0].requests.map((r) => [r.$1, r.$2, r.$3]).toList(),
        [
          [
            'Alpha',
            1,
            ['other'],
          ],
        ],
      );
      expect(harness.sources[1].requests, isEmpty);
      final resultsA = tester.state(find.byType(SearchResultPage));

      // Tab B: an independent live scene (scroll offset and two selections).
      await tester.tap(find.byTooltip('New tab'));
      await settleWorkspace(tester);
      final secondTabId = host.record.activeId!;
      expect(secondTabId, isNot(firstTabId));
      final sceneB = tester.state(find.byType(LocalFavoritesPage));
      final viewportB = find
          .descendant(
            of: find.byType(LocalFavoritesPage),
            matching: find.byType(SmoothCustomScrollView),
          )
          .first;
      final controllerB = tester
          .widget<SmoothCustomScrollView>(viewportB)
          .controller!;
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(find.byType(ComicTile).first),
          scrollDelta: const Offset(0, 420),
          kind: PointerDeviceKind.mouse,
        ),
      );
      await settleWorkspace(tester);
      expect(controllerB.offset, closeTo(420, .01));
      final visible = find
          .byType(ComicTile)
          .hitTestable(at: Alignment.topCenter);
      final firstComic = tester.widget<ComicTile>(visible.at(0)).comic;
      final secondComic = tester.widget<ComicTile>(visible.at(1)).comic;
      await toggleComicCheckbox(tester, visible.at(0));
      await settleWorkspace(tester);
      await toggleComicCheckbox(
        tester,
        find.byWidgetPredicate(
          (w) => w is ComicTile && w.comic.id == secondComic.id,
        ),
      );
      await settleWorkspace(tester);
      final selectedIds = {firstComic.id, secondComic.id};
      final focusB = FocusManager.instance.primaryFocus;
      expect(focusB?.debugLabel, 'comic-card-selection');

      // Back to A, then reorder through the only remaining entry point: a drag.
      await tester.tap(tabKey(firstTabId));
      await settleWorkspace(tester);
      expect(tester.state(find.byType(SearchResultPage)), same(resultsA));
      final requestsBefore = [
        for (final source in harness.sources) source.requests.length,
      ];
      expect(requestsBefore.first, 1);

      await expectNoTabMenu(tester, firstTabId);
      await dragTab(tester, firstTabId, 240);

      expect(
        [for (final tab in host.record.tabs) tab.id],
        [secondTabId, firstTabId],
      );
      expect(
        host.record.activeId,
        firstTabId,
        reason: 'reordering must not move the active tab',
      );
      expect(
        [for (final source in harness.sources) source.requests.length],
        requestsBefore,
        reason: 'a reorder must not re-query the source fixture',
      );
      expect(
        tester.state(find.byType(SearchPage, skipOffstage: false)),
        same(searchA),
      );
      expect(tester.state(find.byType(SearchResultPage)), same(resultsA));
      expect(
        tester
            .widget<TextField>(searchInput(hitTestable: false))
            .controller!
            .text,
        'Alpha',
      );
      final savedSearch =
          host.record.tabs
                  .firstWhere((tab) => tab.id == firstTabId)
                  .routes
                  .lastWhere((route) => route.kind == WorkspacePageKind.search)
                  .view['search']
              as Map;
      expect(savedSearch['keyword'], 'Alpha');
      expect(savedSearch['sourceKey'], 'a');
      expect(savedSearch['options'], ['other']);

      // Tab B still owns the same page, scroll controller and selection.
      await tester.tap(tabKey(secondTabId));
      await settleWorkspace(tester);
      expect(tester.state(find.byType(LocalFavoritesPage)), same(sceneB));
      final restoredViewport = find
          .descendant(
            of: find.byType(LocalFavoritesPage),
            matching: find.byType(SmoothCustomScrollView),
          )
          .first;
      expect(
        tester.widget<SmoothCustomScrollView>(restoredViewport).controller,
        same(controllerB),
      );
      expect(controllerB.offset, closeTo(420, .01));
      expect(
        tester
            .widget<SliverGridComics>(find.byType(SliverGridComics))
            .selections!
            .keys
            .map((c) => (c.sourceKey, c.id)),
        unorderedEquals(selectedIds.map((id) => ('local', id))),
      );
      expect(FocusManager.instance.primaryFocus, same(focusB));
      expect(
        [for (final source in harness.sources) source.requests.length],
        requestsBefore,
        reason: 'restoring a tab after reorder must not re-query the source',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reordered order and active tab survive the persisted snapshot', (
    tester,
  ) async {
    final harness = await pumpWorkspace(tester, sourceKeys: ['a']);
    final host = tester.state<DesktopWorkspaceState>(
      find.byType(DesktopWorkspace),
    );
    final firstTabId = host.record.activeId!;

    // Give the first tab a live view so the snapshot carries more than order.
    await openSearchEntry(tester);
    await tester.enterText(searchInput(), 'Alpha');
    await settleWorkspace(tester);

    await tester.tap(find.byTooltip('New tab'));
    await settleWorkspace(tester);
    final secondTabId = host.record.activeId!;
    expect(secondTabId, isNot(firstTabId));

    await expectNoTabMenu(tester, secondTabId);
    await dragTab(tester, secondTabId, -240);

    expect(
      [for (final tab in host.record.tabs) tab.id],
      [secondTabId, firstTabId],
    );
    expect(host.record.activeId, secondTabId);

    // Restart equivalence: rebuild from the frozen data written to disk.
    final disk =
        jsonDecode(
              File('${harness.root.path}/implicitData.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    final frozen = disk[WorkspaceStore.key] as Map<String, dynamic>;
    expect(
      [for (final tab in frozen['tabs'] as List) tab['id']],
      [secondTabId, firstTabId],
    );
    final restored = WorkspaceRecord.fromJson(
      frozen,
      directory: harness.root.path,
    );
    expect(
      [for (final tab in restored.tabs) tab.id],
      [secondTabId, firstTabId],
    );
    expect(
      restored.activeId,
      secondTabId,
      reason: 'the persisted current tab must survive a restart',
    );
    expect(restored.active!.current.kind, WorkspacePageKind.favorites);
    final restoredFirst = restored.tabs.firstWhere(
      (tab) => tab.id == firstTabId,
    );
    expect(restoredFirst.routes.first.kind, WorkspacePageKind.favorites);
    final restoredSearch = restoredFirst.routes.lastWhere(
      (route) => route.kind == WorkspacePageKind.search,
    );
    expect((restoredSearch.view['search'] as Map)['keyword'], 'Alpha');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'blank double tap opens a tab, tab double tap only activates, blank drag moves the window',
    (tester) async {
      final harness = await pumpWorkspace(tester);
      final host = tester.state<DesktopWorkspaceState>(
        find.byType(DesktopWorkspace),
      );
      final firstTabId = host.record.activeId!;
      expect(host.record.tabs, hasLength(1));

      final dragArea = find.byType(WorkspaceWindowDragArea);
      expect(dragArea, findsOneWidget);
      final rect = tester.getRect(dragArea);
      final blank = Offset(rect.right - 24, rect.center.dy);

      // 1) Pressing and dragging the blank area moves the window.
      workspaceTabPointerOver.value = false;
      await tester.dragFrom(blank, const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(
        harness.windowCalls.where((method) => method == 'startDragging'),
        hasLength(1),
      );

      // 2) Double tap on the blank area opens and activates a new tab.
      await tester.tapAt(blank);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(blank);
      await settleWorkspace(tester);
      expect(host.record.tabs, hasLength(2));
      final newTabId = host.record.tabs.last.id;
      expect(newTabId, isNot(firstTabId));
      expect(host.record.activeId, newTabId);
      expect(host.record.active!.current.kind, WorkspacePageKind.favorites);

      // 3) Double tap on a tab body only activates it; no tab is created.
      final body = tester.getCenter(tabKey(firstTabId));
      await tester.tapAt(body);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(body);
      await settleWorkspace(tester);
      expect(host.record.tabs, hasLength(2));
      expect(host.record.activeId, firstTabId);
      expect(tester.takeException(), isNull);
    },
  );
}
