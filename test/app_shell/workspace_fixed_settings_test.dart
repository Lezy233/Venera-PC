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
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/scroll.dart';
import 'package:venera_next/components/window_frame.dart';
import 'package:venera_next/design_system/breakpoints.dart';
import 'package:venera_next/features/comic_details/comic_details.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/features/favorites/favorites.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/favorites/local_favorites_page.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/features/settings/settings_page.dart';
import 'package:venera_next/features/settings/settings_panel.dart'
    show surfaceKey;
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/comic_type.dart';
import 'package:venera_next/foundation/opencc.dart';
import 'package:venera_next/foundation/res.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import 'package:venera_next/routing/app_navigation.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;
import '../support/comic_card_actions.dart';
import '../support/comic_source_fixture.dart';

/// `workspace/fixed-settings` — settings is a workspace-level fixed page.
///
/// It is opened by the sidebar bottom-left button (`vertical-tabs` form), the
/// `Settings…` menu entry and the `app.openSettings` shortcut, and it never
/// enters a tab's route stack: no settings tab, no title change, no history
/// change, and the covered page stays mounted with its live state.
/// See `openspec/changes/fixed-settings-page`.

class _FixedSettingsSource extends ComicSourceFixture {
  _FixedSettingsSource() : super(key: 'fixed-settings-fixture');

  final requests = <String>[];

  @override
  LoadComicFunc get loadComicInfo => (id) async {
    requests.add(id);
    return Res(
      ComicDetails.fromJson({
        'title': 'Fixed settings details $id',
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
  final _FixedSettingsSource source;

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

Finder get _sidebarSettingsButton => find.descendant(
  of: find.byType(VerticalTabList),
  matching: find.byKey(const ValueKey('vertical-tab-settings')),
);

Finder _entry(String kind) => find.byKey(ValueKey('vertical-tab-entry-$kind'));

DesktopWorkspaceState _workspace(WidgetTester tester) =>
    tester.state<DesktopWorkspaceState>(find.byType(DesktopWorkspace));

List<String> _routes(DesktopWorkspaceState workspace, String tabId) => [
  for (final tab in workspace.record.tabs)
    if (tab.id == tabId) ...[for (final route in tab.routes) route.id],
];

List<List<String>> _allRouteStacks(DesktopWorkspaceState workspace) => [
  for (final tab in workspace.record.tabs)
    [for (final route in tab.routes) route.id],
];

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  Future<_Host> createHost(
    WidgetTester tester, {
    Object? storedPosition = WorkspacePreferences.tabBarPositionTop,
    Map<String, dynamic> Function(String directory)? snapshot,
  }) async {
    final root = Directory.systemTemp.createTempSync('fixed-settings-');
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
      'name': 'Continuity',
      'isNetwork': false,
    };
    if (snapshot != null) {
      appdata.implicitData[WorkspaceStore.key] = snapshot(root.path);
    }
    final manager = LocalFavoritesManager.independent();
    final history = HistoryManager.create();
    final chrome = DesktopChromeController();
    final source = _FixedSettingsSource();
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
    appNavigation.mainNavigatorKey = GlobalKey<NavigatorState>();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (_) async => false,
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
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
      await manager.createFolder('Continuity');
      for (var i = 0; i < 40; i++) {
        await manager.addComic(
          'Continuity',
          FavoriteItem(
            id: 'book-$i',
            name: 'Book ${i.toString().padLeft(2, '0')}',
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

  /// Opens settings the way a user does in each tab bar form.
  Future<void> openSettingsFromShell(WidgetTester tester, bool side) async {
    if (side) {
      await tester.tap(_sidebarSettingsButton.hitTestable());
    } else {
      // The horizontal sidebar's `Settings…` entry (a pane action row).
      await tester.tap(find.widgetWithText(ListTile, 'Settings').hitTestable());
    }
    await settle(tester);
  }

  testWidgets(
    'opening settings in the vertical sidebar leaves the tab stack, title and history alone',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      await setPosition(tester, WorkspacePreferences.tabBarPositionSide);

      final originalPage = tester.state(find.byType(LocalFavoritesPage));
      final viewport = find
          .descendant(
            of: find.byType(LocalFavoritesPage),
            matching: find.byType(SmoothCustomScrollView),
          )
          .first;
      final controller = tester
          .widget<SmoothCustomScrollView>(viewport)
          .controller!;
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(find.byType(ComicTile).first),
          scrollDelta: const Offset(0, 420),
          kind: PointerDeviceKind.mouse,
        ),
      );
      await settle(tester);
      expect(controller.offset, closeTo(420, .01));
      final visible = find
          .byType(ComicTile)
          .hitTestable(at: Alignment.topCenter);
      final first = tester.widget<ComicTile>(visible.at(0)).comic;
      await toggleComicCheckbox(tester, visible.at(0));
      await settle(tester);
      expect(
        tester
            .widget<SliverGridComics>(find.byType(SliverGridComics))
            .selections!
            .keys
            .map((c) => (c.sourceKey, c.id)),
        [('fixed-settings-fixture', first.id)],
      );

      // A saved detail route plus a forward target: the fixed page must leave
      // both the stack and the session-only forward history untouched.
      final firstCard = find
          .byWidgetPredicate((w) => w is ComicTile && w.comic.id == first.id)
          .hitTestable();
      await tester.tapAt(
        tester.getCenter(firstCard),
        buttons: kSecondaryMouseButton,
      );
      await settle(tester);
      await tester.tap(find.text('Details'));
      await settle(tester);
      expect(find.byType(ComicPage), findsOneWidget);
      final tabId = workspace.record.activeId!;
      expect(workspace.record.active!.routes, hasLength(2));
      workspace.back();
      await settle(tester);
      expect(find.byType(ComicPage), findsNothing);
      expect(host.chrome.canForward, isTrue);

      final stack = _routes(workspace, tabId);
      final title = workspaceTitle(workspace.record.active!.current);
      final tabs = [for (final tab in workspace.record.tabs) tab.id];
      expect(title, 'Favorites');

      await openSettingsFromShell(tester, true);

      // The fixed page is up and nothing about the tab changed.
      expect(workspace.settingsOpen, isTrue);
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(workspace.record.activeId, tabId);
      expect([for (final tab in workspace.record.tabs) tab.id], tabs);
      expect(_routes(workspace, tabId), stack);
      expect(
        workspace.record.active!.current.kind,
        WorkspacePageKind.favorites,
      );
      expect(workspaceTitle(workspace.record.active!.current), title);
      expect(host.chrome.canForward, isTrue);
      // The shell back now closes the fixed page instead of popping a tab.
      expect(host.chrome.canGoBack, isTrue);

      // No "Settings" tab appears in the sidebar list.
      expect(
        find.descendant(
          of: find.byType(VerticalTabList),
          matching: find.text('Settings'),
        ),
        findsNothing,
      );
      expect(
        workspace.record.tabs.any(
          (tab) => tab.routes.any(
            (route) => route.kind == WorkspacePageKind.settings,
          ),
        ),
        isFalse,
      );
      // The covered page is still mounted with its scroll and selection.
      expect(tester.state(find.byType(LocalFavoritesPage)), same(originalPage));
      expect(
        tester.widget<SmoothCustomScrollView>(viewport).controller,
        same(controller),
      );
      expect(controller.offset, closeTo(420, .01));
      expect(
        tester
            .widget<SliverGridComics>(find.byType(SliverGridComics))
            .selections!
            .keys
            .map((c) => (c.sourceKey, c.id)),
        [('fixed-settings-fixture', first.id)],
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'switching tabs, fixed entries and new tabs leave the settings fixed page',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      await setPosition(tester, WorkspacePreferences.tabBarPositionSide);

      final originalPage = tester.state(find.byType(LocalFavoritesPage));
      final tabId = workspace.record.activeId!;
      final tabTitle = workspaceTitle(workspace.record.active!.current);

      // A second tab so switching can be observed.
      await tester.tap(_entry('favorites'));
      await settle(tester);
      expect(workspace.record.tabs, hasLength(2));
      expect(workspace.record.activeId, isNot(tabId));
      final secondId = workspace.record.activeId!;

      await openSettingsFromShell(tester, true);
      expect(workspace.settingsOpen, isTrue);
      expect(
        tester.widget<IconButton>(_sidebarSettingsButton).isSelected,
        isTrue,
      );

      // Switching tabs closes the fixed page and shows the target tab.
      await tester.tap(
        find.descendant(
          of: find.byType(VerticalTabList),
          matching: find.byKey(ValueKey(tabId)),
        ),
      );
      await settle(tester);
      expect(workspace.settingsOpen, isFalse);
      expect(
        tester.widget<IconButton>(_sidebarSettingsButton).isSelected,
        isFalse,
      );
      expect(find.byType(SettingsPage), findsNothing);
      expect(workspace.record.activeId, tabId);
      expect(tester.state(find.byType(LocalFavoritesPage)), same(originalPage));
      expect(workspaceTitle(workspace.record.active!.current), tabTitle);

      // Tapping the already active tab also leaves the fixed page.
      await openSettingsFromShell(tester, true);
      expect(workspace.settingsOpen, isTrue);
      await tester.tap(
        find.descendant(
          of: find.byType(VerticalTabList),
          matching: find.byKey(ValueKey(tabId)),
        ),
      );
      await settle(tester);
      expect(workspace.settingsOpen, isFalse);
      expect(workspace.record.activeId, tabId);

      // A fixed entry leaves the fixed page and opens its own root tab.
      await openSettingsFromShell(tester, true);
      expect(workspace.settingsOpen, isTrue);
      final before = workspace.record.tabs.length;
      await tester.tap(_entry('explore'));
      await settle(tester);
      expect(workspace.settingsOpen, isFalse);
      expect(workspace.record.tabs, hasLength(before + 1));
      expect(workspace.record.active!.current.kind, WorkspacePageKind.explore);
      expect(workspace.record.activeId, isNot(secondId));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a second settings activation keeps one fixed page and the shell back closes it',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      await setPosition(tester, WorkspacePreferences.tabBarPositionTop);

      final tabId = workspace.record.activeId!;
      final stacks = _allRouteStacks(workspace);
      final originalPage = tester.state(find.byType(LocalFavoritesPage));
      await openSettingsFromShell(tester, false);
      expect(workspace.settingsOpen, isTrue);
      expect(find.byType(SettingsPage), findsOneWidget);
      // The covered tab page stays mounted in the horizontal form too.
      expect(tester.state(find.byType(LocalFavoritesPage)), same(originalPage));

      // Clicking settings again keeps the same page instead of stacking one.
      await openSettingsFromShell(tester, false);
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(_allRouteStacks(workspace), stacks);
      expect(workspace.record.activeId, tabId);

      // The `Settings…` menu entry and the `app.openSettings` shortcut call
      // the same shell action.
      host.chrome.openSettingsAction();
      await settle(tester);
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(workspace.settingsOpen, isTrue);
      expect(_allRouteStacks(workspace), stacks);

      // The shell back closes the fixed page and returns to the tab page.
      workspace.back();
      await settle(tester);
      expect(workspace.settingsOpen, isFalse);
      expect(find.byType(SettingsPage), findsNothing);
      expect(_allRouteStacks(workspace), stacks);
      expect(workspace.record.activeId, tabId);
      expect(tester.state(find.byType(LocalFavoritesPage)), same(originalPage));
      expect(host.chrome.canGoBack, isFalse);

      // A third-level settings panel owns its own close: the shell back never
      // closes the panel or the fixed page underneath it.
      await openSettingsFromShell(tester, false);
      final panel = SettingsPage.openEditor(
        tester.element(find.byType(SettingsPage)),
        title: 'Editor',
        builder: () => const SizedBox(key: ValueKey('settings-editor-body')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(surfaceKey), findsOneWidget);
      workspace.back();
      await settle(tester);
      expect(find.byKey(surfaceKey), findsOneWidget);
      expect(workspace.settingsOpen, isTrue);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await panel;
      expect(find.byKey(surfaceKey), findsNothing);
      expect(workspace.settingsOpen, isTrue);

      workspace.back();
      await settle(tester);
      expect(workspace.settingsOpen, isFalse);
      expect(find.byType(SettingsPage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compact windows keep their category page inside the settings fixed layer',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      tester.view.physicalSize = const Size(600, 800);
      await settle(tester);
      expect(
        Breakpoints.isCompact(tester.element(find.byType(DesktopWorkspace))),
        isTrue,
      );
      final stacks = _allRouteStacks(workspace);

      host.chrome.openSettingsAction();
      await settle(tester);
      expect(workspace.settingsOpen, isTrue);
      expect(find.byType(SettingsPage), findsOneWidget);

      // The compact single-column category page is pushed inside the fixed
      // layer: no tab route and no root route appears.
      await tester.tap(find.byKey(const ValueKey('settings-category-1')));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage, skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('settings-category-1')), findsNothing);
      expect(_allRouteStacks(workspace), stacks);
      expect(appNavigation.rootNavigatorKey.currentState!.canPop(), isFalse);
      // The shell owns page back, so the settings page draws none of its own.
      expect(
        find.descendant(
          of: find.byType(SettingsPage, skipOffstage: false),
          matching: find.byTooltip('Back'),
        ),
        findsNothing,
      );

      workspace.back();
      await settle(tester);
      expect(workspace.settingsOpen, isTrue);
      expect(find.byKey(const ValueKey('settings-category-1')), findsOneWidget);

      workspace.back();
      await settle(tester);
      expect(workspace.settingsOpen, isFalse);
      expect(find.byType(SettingsPage), findsNothing);
      expect(_allRouteStacks(workspace), stacks);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a restored workspace drops the settings route and falls back to its parent page',
    (tester) async {
      final parent = WorkspaceRouteRecord(kind: WorkspacePageKind.favorites);
      final pushed = WorkspaceRouteRecord(kind: WorkspacePageKind.settings);
      final onlySettings = WorkspaceRouteRecord(
        kind: WorkspacePageKind.settings,
      );
      final withParent = WorkspaceTabRecord(routes: [parent, pushed]);
      final settingsOnly = WorkspaceTabRecord(routes: [onlySettings]);
      final host = await createHost(
        tester,
        storedPosition: WorkspacePreferences.tabBarPositionTop,
        snapshot: (directory) => WorkspaceRecord(
          directory: directory,
          tabs: [withParent, settingsOnly],
          activeId: withParent.id,
          recent: [withParent.id],
        ).freeze(),
      );
      await host.mount(tester);
      final workspace = _workspace(tester);

      // Neither tab keeps a settings route; the parent page is back.
      expect(workspace.record.tabs, hasLength(2));
      for (final tab in workspace.record.tabs) {
        expect(tab.routes.map((route) => route.kind), [
          WorkspacePageKind.favorites,
        ]);
      }
      expect(workspace.record.tabs[0].id, withParent.id);
      expect(workspace.record.tabs[1].id, settingsOnly.id);
      expect(workspace.record.activeId, withParent.id);
      // The restored active tab shows its parent page, not settings.
      expect(workspace.settingsOpen, isFalse);
      expect(find.byType(SettingsPage), findsNothing);
      expect(find.byType(LocalFavoritesPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
