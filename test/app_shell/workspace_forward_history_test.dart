import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/foundation/res.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/app_shell/workspace/desktop_workspace.dart';
import 'package:venera_next/app_shell/workspace/workspace_store.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/features/discovery/discovery.dart';
import 'package:venera_next/features/settings/settings.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/app_page_route.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/log.dart';
import 'package:venera_next/foundation/workspace_record.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;
import '../support/comic_source_fixture.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/features/local_comics/local.dart';
import 'package:venera_next/features/search/search.dart';
import 'package:venera_next/routing/app_navigation.dart';

/// Minimal desktop workspace host. The active tab starts on a real page; every
/// further page is a tracked [AppPageRoute] with a lightweight builder so the
/// navigation model is exercised without loading feature data.
///
/// Settings is no longer a restorable tab route (`workspace/fixed-settings`),
/// so the root record uses a category page and the settings kind stays only as
/// a tracked record the tests push and restore themselves.
class _WorkspaceHarness {
  _WorkspaceHarness({
    required this.tester,
    required this.host,
    required this.chrome,
    required this.navigator,
    required this.rootId,
  });

  final WidgetTester tester;
  final DesktopWorkspaceState host;
  final DesktopChromeController chrome;

  /// The active tab's navigator, captured from the root category page.
  final NavigatorState navigator;
  final String rootId;

  List<String> get stack =>
      host.record.active!.routes.map((record) => record.id).toList();

  /// Restored (forwarded) pages are real routes, so a settings page mounts per
  /// restored settings record; pushed test pages never mount one.
  int get mountedSettingsPages =>
      find.byType(SettingsPage, skipOffstage: false).evaluate().length;

  /// Drains the debounced workspace save the same way the shell tests do, so
  /// no pending timer or write leaks into the next test.
  Future<void> settle() async {
    await tester.pump(const Duration(milliseconds: 400));
    await settleSidebarWork(tester, () => appdata.writeImplicitData());
    await tester.pumpAndSettle();
  }

  /// Pushes a workspace-tracked page into the active tab. [guard] lets a test
  /// hold the page with a rejected [PopScope] before allowing the pop.
  Future<WorkspaceRouteRecord> pushPage(
    String label, {
    WorkspacePageKind kind = WorkspacePageKind.settings,
    ValueNotifier<bool>? guard,
  }) async {
    final record = WorkspaceRouteRecord(kind: kind);
    final content = Center(child: Text(label));
    navigator.push(
      AppPageRoute(
        settings: RouteSettings(arguments: record),
        builder: (_) => guard == null
            ? content
            : ValueListenableBuilder<bool>(
                valueListenable: guard,
                builder: (_, canPop, _) =>
                    PopScope(canPop: canPop, child: content),
              ),
      ),
    );
    await tester.pumpAndSettle();
    return record;
  }

  Future<void> back() async {
    host.back();
    await settle();
  }

  Future<void> forward() async {
    host.forward();
    await settle();
  }
}

Future<_WorkspaceHarness> _mountWorkspace(WidgetTester tester) async {
  final directory = Directory.systemTemp.createTempSync('workspace-forward-');
  final oldPath = App.dataPath, oldCache = App.cachePath;
  final oldSettings = Map<String, dynamic>.from(
    appdata.toJson()['settings'] as Map,
  );
  final oldImplicit = Map<String, dynamic>.from(appdata.implicitData);
  App.dataPath = App.cachePath = directory.path;
  appdata.settings['language'] = 'en-US';
  appdata.implicitData.clear();
  final root = WorkspaceRouteRecord(kind: WorkspacePageKind.categories);
  final tab = WorkspaceTabRecord(routes: [root]);
  appdata.implicitData[WorkspaceStore.key] = WorkspaceRecord(
    directory: directory.path,
    tabs: [tab],
    activeId: tab.id,
    recent: [tab.id],
  ).toJson();
  final chrome = DesktopChromeController();
  // Superseded workspace saves are intentionally logged as errors by the
  // write queue; keep the navigation assertions readable.
  final oldMuted = Log.isMuted;
  Log.isMuted = true;
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1400, 900);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await settleSidebarWork(tester, () => appdata.writeImplicitData());
    chrome.dispose();
    Log.isMuted = oldMuted;
    oldSettings.forEach((key, value) => appdata.settings[key] = value);
    appdata.implicitData = oldImplicit;
    App.dataPath = oldPath;
    App.cachePath = oldCache;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    directory.deleteSync(recursive: true);
  });
  final history = HistoryManager.create();
  await tester.runAsync(() async {
    await history.init();
  });
  addTearDown(() async {
    await tester.runAsync(() async {
      history.close();
    });
  });
  await tester.pumpWidget(
    HistoryScope(
      manager: history,
      child: MaterialApp(
        builder: (context, child) =>
            DesktopChromeScope(controller: chrome, child: child!),
        home: const DesktopWorkspace(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final host = tester.state<DesktopWorkspaceState>(
    find.byType(DesktopWorkspace),
  );
  final navigator = Navigator.of(tester.element(find.byType(CategoriesPage)));
  return _WorkspaceHarness(
    tester: tester,
    host: host,
    chrome: chrome,
    navigator: navigator,
    rootId: root.id,
  );
}

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  testWidgets(
    'forward history restores A-B-C page order across two backs and two forwards',
    (tester) async {
      final harness = await _mountWorkspace(tester);
      final b = await harness.pushPage(
        'page-b',
        kind: WorkspacePageKind.explore,
      );
      final c = await harness.pushPage('page-c');
      expect(harness.stack, [harness.rootId, b.id, c.id]);
      expect(harness.mountedSettingsPages, 0);
      expect(find.byType(ExplorePage, skipOffstage: false), findsNothing);
      expect(harness.chrome.canGoBack, isTrue);
      expect(harness.chrome.canForward, isFalse);

      await harness.back();
      expect(harness.stack, [harness.rootId, b.id]);
      expect(find.text('page-b').hitTestable(), findsOneWidget);
      expect(find.text('page-c'), findsNothing);
      expect(harness.chrome.canGoBack, isTrue);
      expect(harness.chrome.canForward, isTrue);

      await harness.back();
      expect(harness.stack, [harness.rootId]);
      expect(find.text('page-b').hitTestable(), findsNothing);
      expect(harness.chrome.canGoBack, isFalse);
      expect(harness.chrome.canForward, isTrue);

      await harness.forward();
      expect(harness.stack, [harness.rootId, b.id]);
      expect(
        find.byType(ExplorePage, skipOffstage: false),
        findsOneWidget,
        reason: 'forward must rebuild the restored page itself',
      );
      expect(harness.chrome.canGoBack, isTrue);
      expect(harness.chrome.canForward, isTrue);

      await harness.forward();
      expect(harness.stack, [harness.rootId, b.id, c.id]);
      expect(find.byType(ExplorePage, skipOffstage: false), findsOneWidget);
      expect(harness.mountedSettingsPages, 1);
      expect(harness.chrome.canGoBack, isTrue);
      expect(harness.chrome.canForward, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'opening a new page after back discards forward targets and becomes the only target',
    (tester) async {
      final harness = await _mountWorkspace(tester);
      final b = await harness.pushPage('page-b');
      await harness.pushPage('page-c');
      await harness.back();
      expect(harness.chrome.canForward, isTrue);

      final fresh = WorkspaceRouteRecord(kind: WorkspacePageKind.settings);
      harness.host.openCurrent(fresh);
      await harness.settle();
      expect(harness.stack, [harness.rootId, b.id, fresh.id]);
      expect(harness.chrome.canForward, isFalse);

      // A leftover forward target must not resurrect the replaced page.
      await harness.forward();
      expect(harness.stack, [harness.rootId, b.id, fresh.id]);
      expect(find.text('page-c'), findsNothing);

      await harness.back();
      expect(harness.stack, [harness.rootId, b.id]);
      expect(harness.chrome.canForward, isTrue);
      await harness.forward();
      expect(harness.stack, [harness.rootId, b.id, fresh.id]);
      expect(find.text('page-c'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'switching to a root page after back leaves no residual forward',
    (tester) async {
      final harness = await _mountWorkspace(tester);
      final b = await harness.pushPage('page-b');
      await harness.back();
      expect(harness.stack, [harness.rootId]);
      expect(harness.chrome.canForward, isTrue);

      harness.chrome.navigateTo(2);
      await harness.settle();
      expect(harness.stack, hasLength(2));
      expect(harness.stack.first, harness.rootId);
      expect(harness.stack, isNot(contains(b.id)));
      expect(
        harness.host.record.active!.current.kind,
        WorkspacePageKind.explore,
      );
      expect(harness.chrome.canForward, isFalse);

      final afterSwitch = List<String>.of(harness.stack);
      await harness.forward();
      expect(harness.stack, afterSwitch);
      expect(find.text('page-b'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "closing another tab leaves the active tab's forward history intact",
    (tester) async {
      final harness = await _mountWorkspace(tester);
      final b = await harness.pushPage('page-b');
      final c = await harness.pushPage('page-c');
      await harness.back();
      final firstTabId = harness.host.record.activeId!;
      final firstStack = List<String>.of(harness.stack);
      expect(firstStack, [harness.rootId, b.id]);
      expect(harness.chrome.canForward, isTrue);

      // A second tab with its own forward history.
      harness.host.openBackground(
        WorkspaceRouteRecord(kind: WorkspacePageKind.settings),
        activateNow: true,
      );
      await harness.settle();
      final secondTabId = harness.host.record.activeId!;
      expect(secondTabId, isNot(firstTabId));
      harness.host.openCurrent(
        WorkspaceRouteRecord(kind: WorkspacePageKind.settings),
      );
      await harness.settle();
      await harness.back();
      expect(harness.chrome.canForward, isTrue);

      harness.host.activateTab(firstTabId);
      await harness.settle();
      expect(harness.stack, firstStack);
      expect(harness.chrome.canForward, isTrue);

      await harness.host.close(secondTabId);
      await harness.settle();
      expect(
        harness.host.record.tabs.map((tab) => tab.id),
        isNot(contains(secondTabId)),
      );
      expect(harness.stack, firstStack);
      expect(harness.host.record.activeId, firstTabId);
      expect(harness.chrome.canForward, isTrue);

      await harness.forward();
      expect(harness.stack, [harness.rootId, b.id, c.id]);
      expect(harness.mountedSettingsPages, 1);
      expect(harness.chrome.canForward, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a rejected back seeds no forward target and the next normal back still records',
    (tester) async {
      final harness = await _mountWorkspace(tester);
      final b = await harness.pushPage('page-b');
      final guard = ValueNotifier<bool>(false);
      addTearDown(guard.dispose);
      final c = await harness.pushPage('page-c', guard: guard);
      expect(harness.stack, [harness.rootId, b.id, c.id]);

      // The page rejects the back: no pop, so the forward stack stays empty.
      await harness.back();
      expect(harness.stack, [harness.rootId, b.id, c.id]);
      expect(harness.chrome.canForward, isFalse);
      await harness.forward();
      expect(harness.stack, [harness.rootId, b.id, c.id]);

      // A programmatic pop after the rejected back must not be mistaken for
      // it; a leaked pending marker would seed forward here.
      harness.navigator.pop();
      await harness.settle();
      expect(harness.stack, [harness.rootId, b.id]);
      expect(harness.chrome.canForward, isFalse);

      // A real back now records exactly the page it leaves.
      await harness.back();
      expect(harness.stack, [harness.rootId]);
      expect(harness.chrome.canForward, isTrue);
      await harness.forward();
      expect(harness.stack, [harness.rootId, b.id]);
      expect(harness.mountedSettingsPages, 1);
      expect(find.text('page-c'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'author tag search followed by side-button appNavigation.pop keeps forward',
    (tester) async {
      LocalManager.current?.dispose();
      LocalManager(initializeSources: () async {});
      await tester.runAsync(() async {
        await LocalManager().init();
      });
      addTearDown(() => LocalManager.current?.dispose());
      final fakeSource = _TagSource();
      configureComicSourceRegistry(
        all: () => [fakeSource],
        find: (k) => k == fakeSource.key ? fakeSource : null,
        fromIntKey: (_) => fakeSource,
        isEmpty: () => false,
      );
      addTearDown(
        () => configureComicSourceRegistry(
          all: () => [],
          find: (_) => null,
          fromIntKey: (_) => null,
          isEmpty: () => true,
        ),
      );

      final harness = await _mountWorkspace(tester);
      harness.host.openCurrent(
        WorkspaceRouteRecord(
          kind: WorkspacePageKind.comic,
          arguments: {'id': 'c1', 'sourceKey': fakeSource.key},
        ),
      );
      await tester.pumpAndSettle();
      final tagInk = find
          .ancestor(
            of: find.text('AuthorX'),
            matching: find.byWidgetPredicate((w) => w is InkWell),
          )
          .last;
      await tester.ensureVisible(tagInk);
      await tester.pumpAndSettle();
      await tester.tap(tagInk);
      await tester.pumpAndSettle();
      expect(find.byType(SearchResultPage), findsOneWidget);

      // Mouse side button path (MouseBackDetector -> appNavigation.pop).
      appNavigation.pop();
      await harness.settle();
      expect(find.byType(SearchResultPage), findsNothing);
      expect(harness.chrome.canForward, isTrue);
      await harness.forward();
      await tester.pumpAndSettle();
      expect(find.byType(SearchResultPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _TagSource extends ComicSourceFixture {
  _TagSource() : super(key: 'tagsrc');
  @override
  SearchPageData? get searchPageData => const SearchPageData(null, null, null);
  @override
  HandleClickTagEvent? get handleClickTagEvent =>
      (ns, tag) => PageJumpTarget(key, 'search', {'text': tag});
  @override
  LoadComicFunc get loadComicInfo =>
      (id) async => Res(
        ComicDetails.fromJson({
          'title': 'Tag fixture',
          'cover': '',
          'description': '',
          'chapters': <String, dynamic>{'1': 'Ch1'},
          'tags': <String, dynamic>{
            'author': ['AuthorX'],
          },
          'sourceKey': key,
          'comicId': id,
        }),
      );
}
