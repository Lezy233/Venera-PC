import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/app_shell/main_page.dart';
import 'package:venera_next/app_shell/workspace/desktop_workspace.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/loading.dart';
import 'package:venera_next/components/window_frame.dart';
import 'package:venera_next/components/workspace_page_scope.dart';
import 'package:venera_next/features/comic_details/comic_details.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/features/favorites/favorites.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/opencc.dart';
import 'package:venera_next/network/request_scope.dart';
import 'package:venera_next/foundation/res.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import 'package:venera_next/routing/app_navigation.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;
import '../support/comic_source_fixture.dart';

/// `workspace/refresh` — the shell's refresh control reloads the active tab's
/// topmost route (`openspec/changes/workspace-refresh-action`).
///
/// Refreshing is not navigation: it never rewrites the tab's route stack, its
/// forward/back history, the tab order, the titles, the active tab or the
/// saved workspace view, and it never closes or opens a tab. A page without a
/// reload handler — the settings fixed page, a popup route, a page that cannot
/// reload — keeps the control disabled.
class _RefreshSource extends ComicSourceFixture {
  _RefreshSource() : super(key: 'refresh-fixture');

  final requests = <String>[];

  /// Blocks the next details response so the tests can observe a refresh that
  /// is still running.
  Completer<void>? gate;

  @override
  LoadComicFunc get loadComicInfo => (id) async {
    requests.add(id);
    final pending = gate;
    if (pending != null) await pending.future;
    return Res(
      ComicDetails.fromJson({
        'title': 'Refresh details $id',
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
  final _RefreshSource source;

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

const _headerRefreshKey = ValueKey('sidebar-header-refresh');

DesktopWorkspaceState _workspace(WidgetTester tester) =>
    tester.state<DesktopWorkspaceState>(find.byType(DesktopWorkspace));

List<List<String>> _routeStacks(DesktopWorkspaceState workspace) => [
  for (final tab in workspace.record.tabs)
    [for (final route in tab.routes) '${route.kind.name}:${route.id}'],
];

/// The tab order, each tab's title and its active page — what a refresh must
/// never touch.
List<(String, String?)> _tabs(DesktopWorkspaceState workspace) => [
  for (final tab in workspace.record.tabs)
    (
      tab.id,
      tab.current.arguments['title'] as String? ?? tab.current.kind.name,
    ),
];

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  Future<_Host> createHost(WidgetTester tester) async {
    final root = Directory.systemTemp.createTempSync('workspace-refresh-');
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
    appdata.settings['workspaceTabBarPosition'] =
        WorkspacePreferences.tabBarPositionSide;
    appdata.implicitData.clear();
    final manager = LocalFavoritesManager.independent();
    final history = HistoryManager.create();
    final chrome = DesktopChromeController();
    final source = _RefreshSource();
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
      await manager.createFolder('Refresh');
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

  Future<void> openDetails(
    WidgetTester tester,
    DesktopWorkspaceState workspace,
    String id,
  ) async {
    workspace.openCurrent(
      WorkspaceRouteRecord(
        kind: WorkspacePageKind.comic,
        arguments: {
          'id': id,
          'sourceKey': 'refresh-fixture',
          'cover': '',
          'title': 'Refresh $id',
        },
      ),
    );
    await settle(tester);
  }

  testWidgets(
    'refreshing the topmost details page reloads it and leaves the tab stack, '
    'history and view alone',
    (tester) async {
      final host = await createHost(tester);
      await host.mount(tester);
      final workspace = _workspace(tester);
      await openDetails(tester, workspace, 'book');
      expect(host.source.requests, ['book']);
      expect(find.byType(ComicPage), findsOneWidget);

      final chrome = host.chrome;
      expect(chrome.canRefresh, isTrue);
      expect(chrome.refresh, isNotNull);
      // The sidebar header carries the enabled refresh control.
      final button = tester.widget<IconButton>(find.byKey(_headerRefreshKey));
      expect(button.onPressed, isNotNull);

      final stacks = _routeStacks(workspace);
      final tabs = _tabs(workspace);
      final activeId = workspace.record.activeId;
      final canGoBack = chrome.canGoBack, canForward = chrome.canForward;
      final view = Map<String, dynamic>.from(
        workspace.record.tabs.first.routes.last.view,
      );
      final detailsState = tester.state(find.byType(ComicPage));

      // Tapping the shell control runs the page's own reload.
      button.onPressed!.call();
      await tester.pump();
      expect(host.source.requests, ['book', 'book']);
      await settle(tester);

      expect(host.source.requests, ['book', 'book']);
      expect(find.byType(ComicPage), findsOneWidget);
      expect(
        identical(tester.state(find.byType(ComicPage)), detailsState),
        isTrue,
        reason: '刷新 stays on the same route and page state',
      );
      expect(_routeStacks(workspace), stacks);
      expect(_tabs(workspace), tabs);
      expect(workspace.record.activeId, activeId);
      expect(chrome.canGoBack, canGoBack);
      expect(chrome.canForward, canForward);
      expect(
        Map<String, dynamic>.from(workspace.record.tabs.first.routes.last.view),
        view,
      );
      expect(chrome.canRefresh, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a refresh that is still running ignores a second click', (
    tester,
  ) async {
    final host = await createHost(tester);
    await host.mount(tester);
    final workspace = _workspace(tester);
    await openDetails(tester, workspace, 'book');
    expect(host.source.requests, ['book']);

    host.source.gate = Completer<void>();
    unawaited(workspace.refresh());
    await tester.pump();
    expect(host.source.requests, ['book', 'book']);
    // The page shows its existing loading frame while the reload runs.
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    // The control is disabled while the reload runs.
    expect(host.chrome.canRefresh, isFalse);
    expect(
      tester.widget<IconButton>(find.byKey(_headerRefreshKey)).onPressed,
      isNull,
    );

    // A second request while the first one runs does nothing.
    await workspace.refresh();
    await tester.pump();
    expect(host.source.requests, ['book', 'book']);

    host.source.gate!.complete();
    host.source.gate = null;
    await settle(tester);
    expect(host.source.requests, ['book', 'book']);
    expect(host.chrome.canRefresh, isTrue);
    expect(
      tester.widget<IconButton>(find.byKey(_headerRefreshKey)).onPressed,
      isNotNull,
    );
    expect(_routeStacks(workspace), hasLength(1));
    expect(workspace.record.tabs, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the settings fixed page keeps the refresh control disabled', (
    tester,
  ) async {
    final host = await createHost(tester);
    await host.mount(tester);
    final workspace = _workspace(tester);
    await openDetails(tester, workspace, 'book');
    expect(host.chrome.canRefresh, isTrue);

    workspace.openSettings();
    await settle(tester);
    expect(workspace.settingsOpen, isTrue);
    expect(host.chrome.canRefresh, isFalse);
    expect(host.chrome.refresh, isNull);
    expect(
      tester.widget<IconButton>(find.byKey(_headerRefreshKey)).onPressed,
      isNull,
    );
    // A disabled control cannot reload the page it covers.
    await workspace.refresh();
    await tester.pump();
    expect(host.source.requests, ['book']);

    workspace.back();
    await settle(tester);
    expect(workspace.settingsOpen, isFalse);
    expect(host.chrome.canRefresh, isTrue);
    expect(host.source.requests, ['book']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the workspace actions expose refresh and canRefresh', (
    tester,
  ) async {
    final host = await createHost(tester);
    await host.mount(tester);
    final workspace = _workspace(tester);
    final actions = host.chrome.workspaceActions!;
    expect(actions.refresh, isNotNull);
    // The favorites page registers its own reload, so the control is live.
    expect(actions.canRefresh(), isTrue);

    // The settings fixed page covers the tab without entering its stack, and
    // has no reload of its own.
    workspace.openSettings();
    await settle(tester);
    expect(actions.canRefresh(), isFalse);
    workspace.back();
    await settle(tester);

    await openDetails(tester, workspace, 'book');
    expect(actions.canRefresh(), isTrue);
    actions.refresh!();
    await tester.pump();
    expect(host.source.requests, ['book', 'book']);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a LoadingState page reloads through its own loading frame and '
      'unregisters with its route', (tester) async {
    final record = WorkspaceRouteRecord(kind: WorkspacePageKind.favorites);
    final binding = WorkspacePageBinding(record, () {});
    addTearDown(binding.dispose);
    _LoadingFixturePageState.loads = 0;
    _LoadingFixturePageState.gate = null;
    await tester.pumpWidget(
      MaterialApp(
        home: WorkspacePageScope(
          binding: binding,
          child: const _LoadingFixturePage(),
        ),
      ),
    );
    await tester.pump();
    expect(_LoadingFixturePageState.loads, 1);
    expect(find.text('loaded 1'), findsOneWidget);
    expect(binding.refresh, isNotNull);

    _LoadingFixturePageState.gate = Completer<void>();
    final first = binding.refresh!();
    await tester.pump();
    expect(_LoadingFixturePageState.loads, 2);
    // The page's existing loading frame stands in for the old content.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('loaded 1'), findsNothing);

    _LoadingFixturePageState.gate!.complete();
    _LoadingFixturePageState.gate = null;
    await first;
    await tester.pumpAndSettle();
    expect(find.text('loaded 2'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    // Leaving the route withdraws the registration.
    await tester.pumpWidget(const SizedBox());
    expect(binding.refresh, isNull);
    expect(tester.takeException(), isNull);
  });
}

class _LoadingFixturePage extends StatefulWidget {
  const _LoadingFixturePage();

  @override
  State<_LoadingFixturePage> createState() => _LoadingFixturePageState();
}

class _LoadingFixturePageState
    extends LoadingState<_LoadingFixturePage, String> {
  static int loads = 0;
  static Completer<void>? gate;

  @override
  Future<Res<String>> loadData(RequestScope scope) async {
    final round = ++loads;
    final pending = gate;
    if (pending != null) await pending.future;
    scope.check();
    return Res('loaded $round');
  }

  @override
  Widget buildContent(BuildContext context, String data) =>
      Center(child: Text(data));
}
