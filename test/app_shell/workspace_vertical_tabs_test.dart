import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/app_shell/main_page.dart';
import 'package:venera_next/app_shell/workspace/desktop_workspace.dart';
import 'package:venera_next/app_shell/workspace/vertical_tab_list.dart';
import 'package:venera_next/app_shell/workspace/workspace_store.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';
import 'package:venera_next/components/bookshelf_preview.dart';
import 'package:venera_next/components/bookshelf_workspace.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/window_frame.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/comic_details/comic_details.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/features/favorites/favorites.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/favorites/local_favorites_page.dart';
import 'package:venera_next/features/favorites/side_bar.dart';
import 'package:venera_next/features/favorites/sidebar_sections.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/features/settings/settings_page.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/comic_type.dart';
import 'package:venera_next/foundation/global_preference_store.dart';
import 'package:venera_next/foundation/opencc.dart';
import 'package:venera_next/foundation/res.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import 'package:venera_next/routing/app_navigation.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;
import '../support/comic_source_fixture.dart';

/// `workspace/vertical-tabs` — tab bar position preference, the five fixed
/// entries, the reorderable vertical tab list and the sidebar forms.
///
/// Every case mounts the production shell (`MainPage` → `DesktopWorkspace` →
/// `BookshelfWorkspace`), so the assertions exercise the real preference read,
/// the real sidebar slot and the real `VerticalTabList` wiring.

const _kinds = <String>['search', 'home', 'favorites', 'explore', 'categories'];

const _entryLabels = <String>[
  'Search',
  'Home',
  'Favorites',
  'Explore',
  'Categories',
];

class _VerticalTabsSource extends ComicSourceFixture {
  _VerticalTabsSource() : super(key: 'vertical-tabs-fixture');

  final requests = <String>[];

  @override
  LoadComicFunc get loadComicInfo => (id) async {
    requests.add(id);
    return Res(
      ComicDetails.fromJson({
        'title': 'Vertical details $id',
        'cover': '',
        'description': 'Fixture description',
        'tags': <String, dynamic>{},
        'sourceKey': key,
        'comicId': id,
      }),
    );
  };
}

class _Host {
  _Host({
    required this.root,
    required this.manager,
    required this.history,
    required this.chrome,
    required this.source,
  });

  final Directory root;
  final LocalFavoritesManager manager;
  final HistoryManager history;
  final DesktopChromeController chrome;
  final _VerticalTabsSource source;

  Widget tree() => FavoritesScope(
    manager: manager,
    child: HistoryScope(
      manager: history,
      child: MaterialApp(
        navigatorKey: appNavigation.rootNavigatorKey,
        builder: (context, child) =>
            DesktopChromeScope(controller: chrome, child: WindowFrame(child!)),
        home: const MainPage(),
      ),
    ),
  );

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(tree());
    await tester.pumpAndSettle();
  }
}

void _noop() {}

Finder _entry(String kind) => find.byKey(ValueKey('vertical-tab-entry-$kind'));

Finder _verticalTab(String id) => find.descendant(
  of: find.byType(VerticalTabList),
  matching: find.byKey(ValueKey(id)),
);

Finder _verticalTabAt(DesktopWorkspaceState workspace, int index) =>
    _verticalTab(workspace.record.tabs[index].id);

Finder get _settingsButton => find.descendant(
  of: find.byType(VerticalTabList),
  matching: find.byKey(const ValueKey('vertical-tab-settings')),
);

DesktopWorkspaceState _workspace(WidgetTester tester) =>
    tester.state<DesktopWorkspaceState>(find.byType(DesktopWorkspace));

List<String> _tabIds(DesktopWorkspaceState workspace) => [
  for (final tab in workspace.record.tabs) tab.id,
];

List<List<String>> _routeStacks(DesktopWorkspaceState workspace) => [
  for (final tab in workspace.record.tabs)
    [for (final route in tab.routes) route.id],
];

bool _focusInside(WidgetTester tester, Finder ancestor) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context is! Element) return false;
  final target = tester.element(ancestor);
  if (identical(context, target)) return true;
  var inside = false;
  context.visitAncestorElements((element) {
    if (identical(element, target)) {
      inside = true;
      return false;
    }
    return true;
  });
  return inside;
}

/// Keyboard reachability: the entry must own a focusable node, and that node
/// must accept focus without any pointer interaction.
Future<void> _focusEntry(WidgetTester tester, Finder entry) async {
  final icon = find.descendant(of: entry, matching: find.byType(Icon));
  expect(icon, findsWidgets);
  final node = Focus.of(tester.element(icon.first), createDependency: false);
  expect(
    node.canRequestFocus,
    isTrue,
    reason: 'the fixed entry must expose a focusable button node',
  );
  node.requestFocus();
  await tester.pump();
  expect(
    _focusInside(tester, entry),
    isTrue,
    reason: 'keyboard focus must land inside the fixed entry',
  );
}

Future<void> _dragVertically(
  WidgetTester tester,
  Finder item,
  double dy,
) async {
  final gesture = await tester.startGesture(tester.getCenter(item));
  await tester.pump();
  const steps = 10;
  for (var step = 0; step < steps; step++) {
    await gesture.moveBy(Offset(0, dy / steps));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 100));
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  setUp(() {
    workspaceTabDragActive.value = false;
    workspaceTabPointerOver.value = false;
  });

  Future<_Host> createHost(
    WidgetTester tester, {
    Object? storedPosition = WorkspacePreferences.tabBarPositionTop,
    String? initialFolder = 'A',
  }) async {
    final root = Directory.systemTemp.createTempSync('vertical-tabs-');
    final oldPath = App.dataPath, oldCache = App.cachePath;
    final oldSettings = Map<String, dynamic>.from(
      appdata.toJson()['settings'] as Map,
    );
    final oldImplicit = Map<String, dynamic>.from(appdata.implicitData);
    final oldMain = appNavigation.mainNavigatorKey;
    App.dataPath = App.cachePath = root.path;
    appdata.settings['language'] = 'en-US';
    appdata.settings['blockedWords'] = <String>[];
    appdata.settings['favoritesDisplayMode'] = 'gallery';
    appdata.settings['favoritesDensity'] = 'comfortable';
    appdata.settings['favoritesFilterPanelOpen'] = false;
    appdata.settings['initialPage'] = '1';
    appdata.settings['workspaceTabBarPosition'] = storedPosition;
    appdata.implicitData.clear();
    appdata.implicitData['favoriteFolder'] = {
      'name': initialFolder,
      'isNetwork': false,
    };
    final manager = LocalFavoritesManager.independent();
    final history = HistoryManager.create();
    final chrome = DesktopChromeController();
    final source = _VerticalTabsSource();
    configureComicSourceRegistry(
      all: () => [source],
      find: (key) => key == source.key ? source : null,
      fromIntKey: (key) => key == source.key.hashCode ? source : null,
      isEmpty: () => false,
    );
    configureComicWidgets(
      comicPageBuilder:
          ({required id, required sourceKey, cover, title, heroID}) =>
              ComicPage(
                id: id,
                sourceKey: sourceKey,
                cover: cover,
                title: title,
                heroID: heroID,
              ),
      favoriteDisplayStateResolver: () =>
          const ComicFavoriteDisplayState(isGallery: true, galleryColumns: 4),
    );
    final navigator = GlobalKey<NavigatorState>();
    appNavigation.mainNavigatorKey = navigator;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (_) async => false,
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      // Let the post-frame tab disposals run before the chrome and the global
      // settings are restored, so no retained page can observe either.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await settleSidebarWork(tester, () => appdata.writeImplicitData());
      await tester.runAsync(() async {
        await manager.debugWaitForHashedIdsRefresh();
        manager.close();
        history.close();
      });
      chrome.dispose();
      configureComicWidgets();
      configureComicSourceRegistry(
        all: () => [],
        find: (_) => null,
        fromIntKey: (_) => null,
        isEmpty: () => true,
      );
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
      await manager.createFolder('A');
      await manager.createFolder('B');
      for (var i = 0; i < 8; i++) {
        await manager.addComic(
          'A',
          FavoriteItem(
            id: 'book-$i',
            name: 'Book $i',
            coverPath: '',
            author: 'Author',
            type: ComicType.fromKey(source.key),
            tags: const [],
          ),
        );
      }
      await manager.debugWaitForHashedIdsRefresh();
    });
    return _Host(
      root: root,
      manager: manager,
      history: history,
      chrome: chrome,
      source: source,
    );
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 400));
    await settleSidebarWork(tester, () => appdata.writeImplicitData());
    await tester.pump(const Duration(milliseconds: 400));
    await settleSidebarWork(tester, _workspace(tester).waitForSettingsSave);
    await tester.pumpAndSettle();
  }

  Future<void> setPosition(WidgetTester tester, Object? value) async {
    appdata.settings['workspaceTabBarPosition'] = value;
    await settle(tester);
  }

  // ---------------------------------------------------------------------
  // Requirement: 标签栏位置偏好
  // ---------------------------------------------------------------------

  testWidgets(
    'default side: a missing stored preference renders the vertical sidebar shell',
    (tester) async {
      final host = await createHost(tester, storedPosition: null);
      await host.mount(tester);
      final workspace = _workspace(tester);

      // A fresh install ships the side default, and an absent value reads side.
      expect(
        applicationPreferenceDefaults['workspaceTabBarPosition'],
        WorkspacePreferences.tabBarPositionSide,
      );
      expect(WorkspacePreferences.tabBarPosition.normalize(null), 'side');
      expect(
        GlobalPreferenceStore(
          appdata.settings,
        ).read(WorkspacePreferences.tabBarPosition),
        'side',
      );

      expect(workspace.tabBarPosition, 'side');
      expect(workspace.hasSideTabBar, isTrue);
      expect(find.byType(VerticalTabList), findsOneWidget);
      expect(find.byType(WorkspaceTabStrip), findsNothing);
      // The recommended side shape: the five fixed entries above the tab list
      // and no horizontal "New tab" row.
      for (final kind in _kinds) {
        expect(_entry(kind), findsOneWidget);
      }
      expect(
        find.descendant(
          of: find.byType(VerticalTabList),
          matching: find.text('New tab'),
        ),
        findsNothing,
      );
      // The horizontal sidebar entries are gone.
      expect(
        find.widgetWithText(TextButton, 'Search').hitTestable(),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a stored top preference keeps the horizontal shell', (
    tester,
  ) async {
    final host = await createHost(
      tester,
      storedPosition: WorkspacePreferences.tabBarPositionTop,
    );
    await host.mount(tester);
    final workspace = _workspace(tester);

    // Changing the default must not migrate users who already saved "top".
    expect(
      GlobalPreferenceStore(
        appdata.settings,
      ).read(WorkspacePreferences.tabBarPosition),
      'top',
    );
    expect(workspace.tabBarPosition, 'top');
    expect(workspace.hasSideTabBar, isFalse);
    expect(find.byType(WorkspaceTabStrip), findsOneWidget);
    expect(find.byType(VerticalTabList), findsNothing);
    // The horizontal sidebar: Search entry, pane items and the favorites tree.
    expect(
      find.widgetWithText(TextButton, 'Search').hitTestable(),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('favorites-sidebar-tree')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('illegal stored value falls back to side without crashing', (
    tester,
  ) async {
    final host = await createHost(tester, storedPosition: 'diagonal');
    await host.mount(tester);
    final workspace = _workspace(tester);

    expect(workspace.tabBarPosition, 'side');
    expect(find.byType(VerticalTabList), findsOneWidget);
    expect(find.byType(WorkspaceTabStrip), findsNothing);

    // A non-string value is equally invalid and must not break the shell.
    await setPosition(tester, 42);
    expect(workspace.tabBarPosition, 'side');
    expect(find.byType(VerticalTabList), findsOneWidget);
    expect(find.byType(WorkspaceTabStrip), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'switching position keeps tabs, order, active tab, stacks and page state',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);

      await tester.tap(find.byTooltip('New tab'));
      await settle(tester);
      workspace.openBackground(
        WorkspaceRouteRecord(
          kind: WorkspacePageKind.comic,
          arguments: {'id': 'book-0', 'sourceKey': host.source.key},
        ),
        activateNow: true,
      );
      await settle(tester);

      final ids = _tabIds(workspace);
      final activeId = workspace.record.activeId;
      final stacks = _routeStacks(workspace);
      final favoritesStates = tester
          .stateList(find.byType(LocalFavoritesPage))
          .toList();
      final comicState = tester.state(find.byType(ComicPage));
      final requests = List<String>.of(host.source.requests);
      expect(ids, hasLength(3));
      expect(requests, contains('book-0'));

      void expectSessionPreserved() {
        expect(_tabIds(workspace), ids);
        expect(workspace.record.activeId, activeId);
        expect(_routeStacks(workspace), stacks);
        expect(
          tester.stateList(find.byType(LocalFavoritesPage)),
          unorderedEquals(favoritesStates),
          reason: 'switching position must not recreate or reload tabs',
        );
        expect(tester.state(find.byType(ComicPage)), same(comicState));
        expect(
          host.source.requests,
          requests,
          reason: 'switching position must not reload the open details page',
        );
      }

      await setPosition(tester, 'side');
      expect(find.byType(VerticalTabList), findsOneWidget);
      expect(find.byType(WorkspaceTabStrip), findsNothing);
      expectSessionPreserved();

      await setPosition(tester, 'top');
      expect(find.byType(WorkspaceTabStrip), findsOneWidget);
      expect(find.byType(VerticalTabList), findsNothing);
      expectSessionPreserved();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('side position persists to disk and survives a restart', (
    tester,
  ) async {
    final host = await createHost(tester);
    await host.mount(tester);

    // Persist through the real settings path used by the Workspace section.
    await settleSidebarWork(
      tester,
      () async => appdata.updateSettings((draft) {
        GlobalPreferenceStore(
          draft,
        ).write(WorkspacePreferences.tabBarPosition, 'side');
      }),
    );
    final saved =
        jsonDecode(File('${host.root.path}/appdata.json').readAsStringSync())
            as Map<String, dynamic>;
    expect(
      (saved['settings'] as Map)['workspaceTabBarPosition'],
      WorkspacePreferences.tabBarPositionSide,
    );

    // Restart: unmount, forget the in-memory value, reload from disk and mount
    // a fresh shell.
    await tester.pumpWidget(const SizedBox());
    appdata.settings['workspaceTabBarPosition'] =
        WorkspacePreferences.tabBarPositionTop;
    await settleSidebarWork(
      tester,
      () => appdata.loadDataForTesting(host.root.path),
    );
    expect(
      appdata.settings['workspaceTabBarPosition'],
      WorkspacePreferences.tabBarPositionSide,
    );

    await host.mount(tester);
    final workspace = _workspace(tester);
    expect(workspace.tabBarPosition, 'side');
    expect(workspace.hasSideTabBar, isTrue);
    expect(find.byType(VerticalTabList), findsOneWidget);
    expect(find.byType(WorkspaceTabStrip), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // ---------------------------------------------------------------------
  // Requirement: 竖向标签列表的固定入口
  // ---------------------------------------------------------------------

  testWidgets('side mode renders the five fixed entries above the tab list', (
    tester,
  ) async {
    final host = await createHost(tester);
    await host.mount(tester);
    final workspace = _workspace(tester);
    await setPosition(tester, 'side');

    expect(find.byType(VerticalTabList), findsOneWidget);
    final centers = <double>[];
    for (var i = 0; i < _kinds.length; i++) {
      final entry = _entry(_kinds[i]);
      expect(entry, findsOneWidget);
      final button = tester.widget<IconButton>(entry);
      expect(button.tooltip, _entryLabels[i]);
      expect(button.onPressed, isNotNull);
      // Fixed entries are buttons: no close affordance of their own.
      expect(
        find.descendant(of: entry, matching: find.byTooltip('Close tab')),
        findsNothing,
      );
      centers.add(tester.getCenter(entry).dx);
    }
    // Rendered in the declared order (search, home, favorites, explore,
    // categories) inside the button group at the top of the sidebar.
    for (var i = 1; i < centers.length; i++) {
      expect(centers[i], greaterThan(centers[i - 1]));
    }
    final entryBar = tester.getRect(_entry('search'));
    final firstTab = tester.getRect(_verticalTabAt(workspace, 0));
    expect(entryBar.bottom, lessThanOrEqualTo(firstTab.top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('clicking a fixed entry creates and activates that root tab', (
    tester,
  ) async {
    final host = await createHost(tester);
    await host.mount(tester);
    final workspace = _workspace(tester);
    await setPosition(tester, 'side');

    // The Home root page needs application-level scopes (data sync, follow
    // updates) that this shell host does not mount, so its click is covered by
    // `vertical_tab_list_test.dart`; every other root page is mounted here.
    const clickableKinds = <String>[
      'search',
      'favorites',
      'explore',
      'categories',
    ];
    final originalIds = _tabIds(workspace);
    for (final kind in clickableKinds) {
      final before = workspace.record.tabs.length;
      await tester.tap(_entry(kind));
      await settle(tester);
      expect(workspace.record.tabs.length, before + 1);
      expect(workspace.record.activeId, workspace.record.tabs.last.id);
      expect(workspace.record.active!.routes, hasLength(1));
      expect(workspace.record.active!.current.kind.name, kind);
    }
    // The tabs that already existed are preserved, in order.
    expect(_tabIds(workspace).take(originalIds.length), originalIds);
    expect(tester.takeException(), isNull);
  });

  testWidgets('clicking the same fixed entry twice creates independent tabs', (
    tester,
  ) async {
    final host = await createHost(tester);
    await host.mount(tester);
    final workspace = _workspace(tester);
    await setPosition(tester, 'side');

    List<WorkspaceTabRecord> favoritesTabs() => [
      for (final tab in workspace.record.tabs)
        if (tab.current.kind == WorkspacePageKind.favorites) tab,
    ];
    final existing = favoritesTabs().length;
    expect(existing, greaterThanOrEqualTo(1));

    await tester.tap(_entry('favorites'));
    await settle(tester);
    await tester.tap(_entry('favorites'));
    await settle(tester);

    final tabs = favoritesTabs();
    expect(tabs, hasLength(existing + 2));
    final first = tabs[existing];
    final second = tabs[existing + 1];
    expect(first.id, isNot(second.id));
    expect(first.routes.single.id, isNot(second.routes.single.id));
    expect(workspace.record.activeId, second.id);

    // Each tab owns its own stack: navigating inside one leaves the other alone.
    workspace.activateTab(first.id);
    await settle(tester);
    workspace.openCurrent(WorkspaceRouteRecord(kind: WorkspacePageKind.search));
    await settle(tester);
    expect(first.routes, hasLength(2));
    expect(second.routes, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'fixed entries cannot be dragged or closed and survive closing every tab',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      await setPosition(tester, 'side');

      // Every fixed entry creates a fresh root tab; the sidebar has no
      // separate "New tab" row (`design-spec.md` §4).
      await tester.tap(_entry('favorites'));
      await settle(tester);
      final ids = _tabIds(workspace);
      final activeId = workspace.record.activeId;
      expect(ids, hasLength(2));

      // Dragging a fixed entry never reorders the ordinary tabs.
      final gesture = await tester.startGesture(
        tester.getCenter(_entry('favorites')),
      );
      await gesture.moveBy(const Offset(0, 160));
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_tabIds(workspace), ids);
      expect(workspace.record.activeId, activeId);
      expect(workspaceTabDragActive.value, isFalse);

      // Closing every ordinary tab never removes the fixed entries.
      var guard = 0;
      while (workspace.record.tabs.isNotEmpty && guard++ < 8) {
        final id = workspace.record.tabs.first.id;
        await tester.tap(
          find
              .descendant(
                of: _verticalTab(id),
                matching: find.byTooltip('Close tab'),
              )
              .hitTestable(),
        );
        await settle(tester);
      }
      expect(workspace.record.tabs, isEmpty);
      for (final kind in _kinds) {
        expect(_entry(kind), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('fixed entries are keyboard focusable and activate with Enter', (
    tester,
  ) async {
    final host = await createHost(tester);
    await host.mount(tester);
    final workspace = _workspace(tester);
    await setPosition(tester, 'side');

    final before = workspace.record.tabs.length;
    await _focusEntry(tester, _entry('explore'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);

    expect(workspace.record.tabs.length, before + 1);
    expect(workspace.record.activeId, workspace.record.tabs.last.id);
    expect(workspace.record.active!.current.kind, WorkspacePageKind.explore);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'side mode puts the fixed entries at the top and settings at the bottom left',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      await setPosition(tester, 'side');

      final list = find.byType(VerticalTabList);
      final listRect = tester.getRect(list);
      final entryRects = [
        for (final kind in _kinds) tester.getRect(_entry(kind)),
      ];
      final firstTab = tester.getRect(_verticalTabAt(workspace, 0));
      final settingsRect = tester.getRect(_settingsButton);

      // No separate "New tab" row: the five fixed entries are the top group.
      expect(
        find.descendant(of: list, matching: find.text('New tab')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: list,
          matching: find.byKey(const ValueKey('vertical-tab-new')),
        ),
        findsNothing,
      );
      expect(entryRects.first.top, greaterThanOrEqualTo(listRect.top));
      expect(
        entryRects.first.top - listRect.top,
        lessThanOrEqualTo(AppSpacing.sm * 3),
      );
      for (var i = 1; i < entryRects.length; i++) {
        expect(
          entryRects[i].center.dx,
          greaterThan(entryRects[i - 1].center.dx),
        );
        expect(entryRects[i].center.dy, entryRects[0].center.dy);
      }
      expect(entryRects.first.bottom, lessThanOrEqualTo(firstTab.top));
      expect(firstTab.bottom, lessThanOrEqualTo(settingsRect.top));

      // Settings is in the bottom-left corner and exposes its tooltip.
      expect(listRect.bottom - settingsRect.bottom, lessThanOrEqualTo(16));
      expect(settingsRect.left - listRect.left, lessThanOrEqualTo(16));
      expect(
        find.descendant(
          of: find.byType(VerticalTabList),
          matching: find.byTooltip('Settings'),
        ),
        findsOneWidget,
      );
      // The same square icon button as the five fixed entries: no text label,
      // the same hit height, icon size and foreground color.
      expect(_settingsButton, findsOneWidget);
      expect(
        find.descendant(of: _settingsButton, matching: find.text('Settings')),
        findsNothing,
      );
      expect(settingsRect.height, entryRects.first.height);
      expect(settingsRect.width, settingsRect.height);
      final settingsIcon = tester.widget<Icon>(
        find.descendant(of: _settingsButton, matching: find.byType(Icon)),
      );
      final entryIcon = tester.widget<Icon>(
        find.descendant(of: _entry('search'), matching: find.byType(Icon)),
      );
      expect(settingsIcon.size, AppSizes.shellIconSize);
      expect(settingsIcon.size, entryIcon.size);
      final scheme = Theme.of(tester.element(_settingsButton)).colorScheme;
      final settingsButton = tester.widget<IconButton>(_settingsButton);
      final entryButton = tester.widget<IconButton>(_entry('search'));
      expect(settingsButton.color, scheme.shellForeground);
      expect(entryButton.color, scheme.shellForeground);
      expect(settingsButton.style?.shape, entryButton.style?.shape);

      // A fixed entry and settings are keyboard focusable and activate with
      // Enter.
      final tabsBefore = workspace.record.tabs.length;
      await _focusEntry(tester, _entry('categories'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(workspace.record.tabs, hasLength(tabsBefore + 1));
      expect(
        workspace.record.active!.current.kind,
        WorkspacePageKind.categories,
      );

      final activeId = workspace.record.activeId;
      final stacksBefore = _routeStacks(workspace);
      final titlesBefore = [
        for (final tab in workspace.record.tabs) workspaceTitle(tab.current),
      ];
      await _focusEntry(tester, _settingsButton);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      // Settings is a workspace fixed page: the tab keeps its identity, its
      // route stack and its title, and the sidebar button reads as selected.
      expect(workspace.record.activeId, activeId);
      expect(_routeStacks(workspace), stacksBefore);
      expect([
        for (final tab in workspace.record.tabs) workspaceTitle(tab.current),
      ], titlesBefore);
      expect(workspace.settingsOpen, isTrue);
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(tester.widget<IconButton>(_settingsButton).isSelected, isTrue);

      // The workspace back closes the fixed page instead of popping the tab.
      workspace.back();
      await settle(tester);
      expect(workspace.settingsOpen, isFalse);
      expect(find.byType(SettingsPage), findsNothing);
      expect(tester.widget<IconButton>(_settingsButton).isSelected, isFalse);
      expect(_routeStacks(workspace), stacksBefore);

      // Pointer activation on the settings button uses the same path.
      await tester.tap(_settingsButton.hitTestable());
      await settle(tester);
      expect(workspace.settingsOpen, isTrue);
      expect(workspace.record.activeId, activeId);
      expect(_routeStacks(workspace), stacksBefore);
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  // ---------------------------------------------------------------------
  // Requirement: 竖向普通标签列表
  // ---------------------------------------------------------------------

  testWidgets(
    'vertical drag reorders tabs, keeps the active tab and persists the order',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      await setPosition(tester, 'side');

      // Fixed-entry clicks create fresh root tabs (no "New tab" row).
      await tester.tap(_entry('favorites'));
      await settle(tester);
      await tester.tap(_entry('favorites'));
      await settle(tester);
      final ids = _tabIds(workspace);
      final activeId = workspace.record.activeId;
      expect(ids, hasLength(3));
      expect(activeId, ids.last);

      await _dragVertically(tester, _verticalTabAt(workspace, 0), 52);
      expect(_tabIds(workspace), [ids[1], ids[0], ids[2]]);
      expect(workspace.record.activeId, activeId);
      expect(workspaceTabDragActive.value, isFalse);

      await _dragVertically(tester, _verticalTabAt(workspace, 2), -52);
      expect(_tabIds(workspace), [ids[1], ids[2], ids[0]]);
      expect(workspace.record.activeId, activeId);

      // The reordered order reaches the persisted snapshot.
      await settle(tester);
      final snapshot =
          appdata.implicitData[WorkspaceStore.key] as Map<String, dynamic>;
      expect([
        for (final tab in snapshot['tabs'] as List) (tab as Map)['id'],
      ], _tabIds(workspace));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the fixed entries stay visible and clickable at the top of a long list',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      await setPosition(tester, 'side');

      for (var i = 0; i < 24; i++) {
        workspace.openBackground(
          WorkspaceRouteRecord(kind: WorkspacePageKind.favorites),
        );
      }
      await settle(tester);

      final list = find
          .descendant(
            of: find.byType(VerticalTabList),
            matching: find.byType(Scrollable),
          )
          .first;
      final position = tester.state<ScrollableState>(list).position;
      expect(
        position.maxScrollExtent,
        greaterThan(0),
        reason: 'the tab list must actually overflow before scrolling',
      );
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();

      expect(
        _verticalTabAt(
          workspace,
          workspace.record.tabs.length - 1,
        ).hitTestable(),
        findsOneWidget,
      );
      for (final kind in _kinds) {
        expect(_entry(kind).hitTestable(), findsOneWidget);
      }

      final before = workspace.record.tabs.length;
      await tester.tap(_entry('favorites').hitTestable());
      await settle(tester);
      expect(workspace.record.tabs.length, before + 1);
      expect(workspace.record.activeId, workspace.record.tabs.last.id);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'double tapping blank space creates a tab while double tapping a tab only activates',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      await setPosition(tester, 'side');

      await tester.tap(_entry('favorites'));
      await settle(tester);
      final ids = _tabIds(workspace);
      expect(ids, hasLength(2));

      final listRect = tester.getRect(find.byType(VerticalTabList));
      final lastTab = tester.getRect(_verticalTabAt(workspace, 1));
      final settings = tester.getRect(_settingsButton);
      final blank = Offset(
        listRect.center.dx,
        (lastTab.bottom + settings.top) / 2,
      );
      expect(blank.dy, greaterThan(lastTab.bottom));
      expect(blank.dy, lessThan(settings.top));

      await tester.tapAt(blank);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(blank);
      await settle(tester);
      expect(workspace.record.tabs.length, ids.length + 1);
      expect(workspace.record.activeId, workspace.record.tabs.last.id);
      expect(_tabIds(workspace).take(ids.length), ids);

      // A double tap on a tab body only activates that tab.
      final target = workspace.record.tabs.first.id;
      await tester.tap(_verticalTab(target));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(_verticalTab(target));
      await settle(tester);
      expect(workspace.record.tabs.length, ids.length + 1);
      expect(workspace.record.activeId, target);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'dropping a comic on the vertical list opens a background tab without reordering',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      await setPosition(tester, 'side');

      final ids = _tabIds(workspace);
      final activeId = workspace.record.activeId;
      final card = find.byType(ComicTile).hitTestable().first;
      final comic = tester.widget<ComicTile>(card).comic;

      final gesture = await tester.startGesture(
        tester.getCenter(card),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(0, -30));
      await tester.pump();
      await gesture.moveTo(tester.getCenter(find.byType(VerticalTabList)));
      await tester.pump();
      await gesture.up();
      await settle(tester);

      expect(workspace.record.tabs.length, ids.length + 1);
      expect(_tabIds(workspace).take(ids.length), ids);
      final created = workspace.record.tabs.last;
      expect(created.current.kind, WorkspacePageKind.comic);
      expect(created.current.arguments['id'], comic.id);
      expect(created.current.arguments['sourceKey'], comic.sourceKey);
      expect(
        workspace.record.activeId,
        activeId,
        reason: 'a dropped comic opens in the background',
      );
      expect(workspaceTabDragActive.value, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'right clicking a vertical tab opens no menu and starts no drag',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      await setPosition(tester, 'side');

      await tester.tap(_entry('favorites'));
      await settle(tester);
      final ids = _tabIds(workspace);
      final activeId = workspace.record.activeId;

      await tester.tap(
        _verticalTabAt(workspace, 0),
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();

      expect(find.byType(PopupMenuItem), findsNothing);
      expect(find.text('Move left'), findsNothing);
      expect(find.text('Move right'), findsNothing);
      expect(_tabIds(workspace), ids);
      expect(workspace.record.activeId, activeId);
      expect(workspaceTabDragActive.value, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  // ---------------------------------------------------------------------
  // Requirement: 竖向模式与侧栏形态
  // ---------------------------------------------------------------------

  testWidgets(
    'side mode preview stays open across fixed-entry, switch and close clicks '
    'while the pointer remains in the panel, then closes after leaving',
    (tester) async {
      resetBookshelfPreview();
      addTearDown(resetBookshelfPreview);
      final host = await createHost(
        tester,
        storedPosition: WorkspacePreferences.tabBarPositionSide,
      );
      appdata.implicitData['bookshelfExpanded'] = false;
      await host.mount(tester);
      final workspace = _workspace(tester);
      expect(workspace.hasSideTabBar, isTrue);

      final preview = find.byKey(const ValueKey('bookshelf-hover-preview'));
      expect(preview, findsNothing);
      final hotZone = find.byKey(const ValueKey('bookshelf-edge-hot-zone'));
      expect(hotZone, findsOneWidget);
      expect(AppSizes.sidebarEdgeHotZoneWidth, 16);
      expect(tester.getSize(hotZone).width, 16);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(1200, 700));
      await tester.pump();

      final rect = tester.getRect(hotZone);
      await mouse.moveTo(Offset(rect.left + rect.width * 0.75, 450));
      await tester.pump();
      expect(preview, findsNothing);
      await tester.pump(AppMotion.fast);
      await tester.pumpAndSettle();
      expect(preview, findsOneWidget);

      // Move the pointer into the floating panel; all following clicks happen
      // while it stays there.
      await mouse.moveTo(tester.getCenter(preview));
      await tester.pump();
      expect(preview, findsOneWidget);

      final initialCount = workspace.record.tabs.length;
      final searchEntry = find.descendant(
        of: preview,
        matching: find.byKey(const ValueKey('vertical-tab-entry-search')),
      );
      expect(searchEntry, findsOneWidget);
      await tester.tap(searchEntry);
      await settle(tester);
      expect(workspace.record.tabs, hasLength(initialCount + 1));
      expect(preview, findsOneWidget);

      // Switch to the first tab.
      final firstId = workspace.record.tabs.first.id;
      final firstTab = find.descendant(
        of: preview,
        matching: find.byKey(ValueKey(firstId)),
      );
      expect(firstTab, findsOneWidget);
      await tester.tapAt(tester.getTopLeft(firstTab) + const Offset(40, 20));
      await settle(tester);
      expect(workspace.record.activeId, firstId);
      expect(preview, findsOneWidget);

      // Close the current (active) tab.
      final closeButton = find.descendant(
        of: firstTab,
        matching: find.byTooltip('Close tab'),
      );
      expect(closeButton, findsOneWidget);
      await tester.tap(closeButton);
      await settle(tester);
      expect(workspace.record.tabs, hasLength(initialCount));
      expect(workspace.record.activeId, isNot(firstId));
      expect(preview, findsOneWidget);

      // Clicking a fixed entry creates and activates a new tab, still open.
      final favoritesEntry = find.descendant(
        of: preview,
        matching: find.byKey(const ValueKey('vertical-tab-entry-favorites')),
      );
      expect(favoritesEntry, findsOneWidget);
      await tester.tap(favoritesEntry);
      await settle(tester);
      expect(workspace.record.tabs, hasLength(initialCount + 1));
      expect(
        workspace.record.active!.current.kind,
        WorkspacePageKind.favorites,
      );
      expect(preview, findsOneWidget);

      // Only leaving the panel and crossing the grace period closes it.
      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      expect(preview, findsOneWidget);
      await tester.pump(AppMotion.fast);
      await tester.pumpAndSettle();
      expect(preview, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('side mode sidebar renders no favorites tree', (tester) async {
    final host = await createHost(tester);
    await host.mount(tester);

    expect(
      find.byKey(const ValueKey('favorites-sidebar-tree')),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is FavoritesFolderSidebar && !widget.withAppbar,
      ),
      findsOneWidget,
    );

    await setPosition(tester, 'side');

    expect(find.byType(VerticalTabList), findsOneWidget);
    // The folder bar belongs to the favorites page in both tab-bar positions
    // (`design-spec.md` §7.5); the workspace sidebar keeps only the tabs.
    expect(
      find.descendant(
        of: find.byType(VerticalTabList),
        matching: find.byType(FavoritesFolderSidebar),
      ),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('favorites-sidebar-tree')),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is FavoritesFolderSidebar && !widget.withAppbar,
      ),
      findsOneWidget,
    );
    // The horizontal sidebar entries are replaced by the fixed entries.
    expect(
      find.widgetWithText(TextButton, 'Search').hitTestable(),
      findsNothing,
    );
    expect(find.text('Home').hitTestable(), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the favorites tab keeps the in-page folder bar with remembered state',
    (tester) async {
      // Start without a selected folder: the first selection then mounts the
      // folder page instead of replacing an already mounted one.
      final host = await createHost(tester, initialFolder: null);
      await host.mount(tester);
      await setPosition(tester, 'side');

      final tree = find.byWidgetPredicate(
        (widget) => widget is FavoritesFolderSidebar && !widget.withAppbar,
      );
      final chooser = find.byWidgetPredicate(
        (widget) => widget is FavoritesFolderSidebar && widget.withAppbar,
      );
      expect(tree, findsOneWidget);
      expect(chooser, findsNothing);
      for (final group in ['Local', 'Series', 'Network']) {
        expect(
          find.descendant(of: tree, matching: find.text(group)),
          findsOneWidget,
        );
      }

      // Collapsing a group is remembered by the shared section state.
      await tester.tap(find.descendant(of: tree, matching: find.text('Local')));
      await tester.pump();
      expect(
        tester
            .widget<FavoritesFolderSidebar>(tree)
            .sections!
            .expanded(FavoriteSidebarSection.local),
        isFalse,
      );
      expect(find.descendant(of: tree, matching: find.text('A')), findsNothing);
      expect(find.descendant(of: tree, matching: find.text('B')), findsNothing);
      await tester.tap(find.descendant(of: tree, matching: find.text('Local')));
      await tester.pump();

      // Selecting a folder updates the content and keeps the bar expanded.
      await tester.tap(find.descendant(of: tree, matching: find.text('B')));
      await settle(tester);
      expect(tree, findsOneWidget);
      expect(chooser, findsNothing);
      expect(
        tester
            .widget<LocalFavoritesPage>(find.byType(LocalFavoritesPage))
            .folder,
        'B',
      );

      // Narrow windows keep the overlay selector; the page-header switch
      // closes and reopens it.
      tester.view.physicalSize = const Size(600, 900);
      await tester.pumpAndSettle();
      expect(chooser, findsOneWidget);
      expect(tree, findsNothing);
      await tester.tap(
        find.descendant(of: chooser, matching: find.byType(CloseButton)),
      );
      await tester.pumpAndSettle();
      expect(chooser, findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('favorites-folder-bar-switch')),
      );
      await tester.pumpAndSettle();
      expect(chooser, findsOneWidget);

      // Back on top the persistent tree returns with the same selection.
      tester.view.physicalSize = const Size(1400, 900);
      await setPosition(tester, 'top');
      expect(chooser, findsNothing);
      expect(tree, findsOneWidget);
      expect(
        tester
            .widget<LocalFavoritesPage>(find.byType(LocalFavoritesPage))
            .folder,
        'B',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'immersive reading hides the sidebar and vertical list, then restores them',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      await setPosition(tester, 'side');

      final activeId = workspace.record.activeId;
      final chrome = DesktopChromeScope.maybeRead(
        tester.element(find.byType(DesktopWorkspace)),
      )!;
      chrome.setReaderActions(
        const DesktopReaderActions(
          openSettings: _noop,
          openChapters: _noop,
          toggleThumbnails: _noop,
          immersive: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VerticalTabList), findsNothing);
      expect(find.byType(BookshelfWorkspace), findsOneWidget);
      expect(workspace.record.activeId, activeId);

      chrome.setReaderActions(null);
      await tester.pumpAndSettle();
      expect(find.byType(VerticalTabList), findsOneWidget);
      expect(workspace.record.activeId, activeId);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the compact overlay sidebar shows fixed entries and tabs', (
    tester,
  ) async {
    final host = await createHost(tester);
    await host.mount(tester);
    await setPosition(tester, 'side');

    tester.view.physicalSize = const Size(600, 900);
    await tester.pumpAndSettle();
    // The side-mode shell has no independent top bar toggle; the folded
    // sidebar keeps it in the floating nav capsule at the content's top-left
    // corner (`design-spec.md` §4) until the overlay opens.
    expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
    expect(find.byKey(const ValueKey('floating-nav-cluster')), findsOneWidget);
    host.chrome.toggleBookshelf();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('floating-nav-cluster')), findsNothing);
    expect(find.byKey(const ValueKey('bookshelf-scrim')), findsOneWidget);
    expect(find.byType(VerticalTabList), findsOneWidget);
    for (final kind in _kinds) {
      expect(_entry(kind), findsOneWidget);
    }
    expect(
      find.byWidgetPredicate(
        (widget) => widget is FavoritesFolderSidebar && !widget.withAppbar,
      ),
      findsNothing,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bookshelf-scrim')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // ---------------------------------------------------------------------
  // Requirement: 拖拽放下后先完成重排再判断收起
  // ---------------------------------------------------------------------

  Future<(String, String, Finder, TestGesture)> openPreviewWithTwoTabs(
    WidgetTester tester,
  ) async {
    final workspace = _workspace(tester);
    final aId = workspace.record.activeId!;
    workspace.openBackground(
      WorkspaceRouteRecord(
        kind: WorkspacePageKind.favorites,
        arguments: {'title': 'B'},
      ),
    );
    await settle(tester);
    final ids = _tabIds(workspace);
    expect(ids, hasLength(2));
    expect(ids.first, aId);
    expect(workspace.record.activeId, aId);

    final preview = find.byKey(const ValueKey('bookshelf-hover-preview'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(1200, 700));
    await tester.pump();
    final hotRect = tester.getRect(
      find.byKey(const ValueKey('bookshelf-edge-hot-zone')),
    );
    await mouse.moveTo(Offset(hotRect.left + hotRect.width * 0.75, 450));
    await tester.pump();
    await tester.pump(AppMotion.fast);
    await tester.pumpAndSettle();
    expect(preview, findsOneWidget);
    return (ids[0], ids[1], preview, mouse);
  }

  testWidgets(
    'vertical drop inside the hover preview reorders before the preview can hide',
    (tester) async {
      resetBookshelfPreview();
      addTearDown(resetBookshelfPreview);
      final host = await createHost(
        tester,
        storedPosition: WorkspacePreferences.tabBarPositionSide,
      );
      appdata.implicitData['bookshelfExpanded'] = false;
      await host.mount(tester);
      final workspace = _workspace(tester);
      final (aId, bId, preview, mouse) = await openPreviewWithTwoTabs(tester);

      final tabA = find.descendant(
        of: preview,
        matching: find.byKey(ValueKey(aId)),
      );
      final tabB = find.descendant(
        of: preview,
        matching: find.byKey(ValueKey(bId)),
      );
      await mouse.moveTo(tester.getCenter(tabB));
      await tester.pump();
      expect(preview, findsOneWidget);

      // Real ReorderableDragStartListener path: drag B up onto A's top edge.
      final start = tester.getCenter(tabB);
      final target = Offset(start.dx, tester.getRect(tabA).top + 4);
      await mouse.down(start);
      await tester.pump();
      expect(workspaceTabDragActive.value, isTrue);
      const steps = 10;
      for (var step = 1; step <= steps; step++) {
        await mouse.moveTo(Offset.lerp(start, target, step / steps)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 100));
      expect(workspaceTabDragActive.value, isTrue);
      expect(preview, findsOneWidget);

      await mouse.up();
      await tester.pump();
      // The 250 ms drop animation is still running: the hold and preview stay.
      expect(workspaceTabDragActive.value, isTrue);
      expect(preview, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      expect(workspaceTabDragActive.value, isTrue);
      expect(preview, findsOneWidget);

      // Past the drop animation `onReorder` has run and released the hold.
      await tester.pump(const Duration(milliseconds: 300));
      expect(workspaceTabDragActive.value, isFalse);
      expect(_tabIds(workspace), [bId, aId]);
      expect(workspace.record.activeId, aId);
      expect(preview, findsOneWidget);

      // The pointer is still in the panel; leaving now starts the grace period.
      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      expect(preview, findsOneWidget);
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      await tester.pumpAndSettle();
      expect(preview, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'vertical drop outside the hover preview closes it after the grace period',
    (tester) async {
      resetBookshelfPreview();
      addTearDown(resetBookshelfPreview);
      final host = await createHost(
        tester,
        storedPosition: WorkspacePreferences.tabBarPositionSide,
      );
      appdata.implicitData['bookshelfExpanded'] = false;
      await host.mount(tester);
      final workspace = _workspace(tester);
      final (aId, bId, preview, mouse) = await openPreviewWithTwoTabs(tester);
      final tabB = find.descendant(
        of: preview,
        matching: find.byKey(ValueKey(bId)),
      );
      await mouse.moveTo(tester.getCenter(tabB));
      await tester.pump();

      final start = tester.getCenter(tabB);
      final target = Offset(600, start.dy);
      await mouse.down(start);
      await tester.pump();
      expect(workspaceTabDragActive.value, isTrue);
      const steps = 10;
      for (var step = 1; step <= steps; step++) {
        await mouse.moveTo(Offset.lerp(start, target, step / steps)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 100));
      expect(preview, findsOneWidget);

      await mouse.up();
      await tester.pump();
      expect(workspaceTabDragActive.value, isTrue);
      expect(preview, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      expect(workspaceTabDragActive.value, isTrue);
      expect(preview, findsOneWidget);
      // The no-op reorder still releases through the >250 ms fallback; the
      // drop point is outside the panel so the grace period starts.
      await tester.pump(const Duration(milliseconds: 150));
      expect(workspaceTabDragActive.value, isFalse);
      expect(_tabIds(workspace), [aId, bId]);
      expect(preview, findsOneWidget);
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      await tester.pumpAndSettle();
      expect(preview, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'pressing a vertical tab without moving releases the hold without sticking',
    (tester) async {
      resetBookshelfPreview();
      addTearDown(resetBookshelfPreview);
      final host = await createHost(
        tester,
        storedPosition: WorkspacePreferences.tabBarPositionSide,
      );
      appdata.implicitData['bookshelfExpanded'] = false;
      await host.mount(tester);
      final workspace = _workspace(tester);
      final (aId, bId, preview, mouse) = await openPreviewWithTwoTabs(tester);
      final tabB = find.descendant(
        of: preview,
        matching: find.byKey(ValueKey(bId)),
      );
      await mouse.moveTo(tester.getCenter(tabB));
      await tester.pump();

      final center = tester.getCenter(tabB);
      await mouse.down(center);
      await tester.pump();
      expect(workspaceTabDragActive.value, isTrue);
      await mouse.up();
      await tester.pump();
      expect(workspaceTabDragActive.value, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      expect(workspaceTabDragActive.value, isTrue);
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        workspaceTabDragActive.value,
        isTrue,
        reason: 'the no-move fallback must not release before 250 ms',
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(workspaceTabDragActive.value, isFalse);
      expect(_tabIds(workspace), [aId, bId]);
      // The pointer is still inside the panel, so the preview stays.
      expect(preview, findsOneWidget);

      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      expect(preview, findsOneWidget);
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      await tester.pumpAndSettle();
      expect(preview, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
