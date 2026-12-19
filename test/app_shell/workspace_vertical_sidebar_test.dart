import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/app_shell/main_page.dart';
import 'package:venera_next/app_shell/workspace/desktop_workspace.dart';
import 'package:venera_next/app_shell/workspace/vertical_tab_list.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';
import 'package:venera_next/components/bookshelf_preview.dart';
import 'package:venera_next/components/bookshelf_workspace.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/desktop_top_bar.dart';
import 'package:venera_next/components/floating_nav_scope.dart';
import 'package:venera_next/components/window_frame.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/favorites/favorites_manager.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/favorites/local_favorites_page.dart';
import 'package:venera_next/features/favorites/side_bar.dart';
import 'package:venera_next/features/favorites/sidebar_sections.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/opencc.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import 'package:venera_next/routing/app_navigation.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;

typedef _Harness = ({Directory root});

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  Future<void> settleWorkspace(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 400));
    await settleSidebarWork(tester, () => appdata.writeImplicitData());
    await tester.pumpAndSettle();
  }

  Future<_Harness> pumpWorkspace(
    WidgetTester tester, {
    bool bookshelfExpanded = true,
  }) async {
    final root = Directory.systemTemp.createTempSync('vertical-sidebar-');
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
    appdata.implicitData['bookshelfExpanded'] = bookshelfExpanded;
    appdata.implicitData['favoriteFolder'] = {
      'name': 'Continuity',
      'isNetwork': false,
    };
    final manager = LocalFavoritesManager.independent();
    final history = HistoryManager.create();
    final chrome = DesktopChromeController();
    final navigator = GlobalKey<NavigatorState>();
    final oldMain = appNavigation.mainNavigatorKey;
    appNavigation.mainNavigatorKey = navigator;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (_) async => false,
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
    return (root: root);
  }

  testWidgets(
    'side tab bar swaps the sidebar to vertical tabs in expanded, compact and immersive forms',
    (tester) async {
      await pumpWorkspace(tester);
      expect(find.byType(WorkspaceTabStrip), findsOneWidget);
      expect(find.byType(VerticalTabList), findsNothing);
      expect(
        find.widgetWithText(TextButton, 'Search').hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Home').hitTestable(), findsOneWidget);

      appdata.settings['workspaceTabBarPosition'] = 'side';
      await settleWorkspace(tester);
      expect(find.byType(WorkspaceTabStrip), findsNothing);
      expect(find.byType(VerticalTabList), findsOneWidget);
      for (final kind in [
        'search',
        'home',
        'favorites',
        'explore',
        'categories',
      ]) {
        expect(
          find.byKey(ValueKey('vertical-tab-entry-$kind')),
          findsOneWidget,
        );
      }
      expect(
        find.widgetWithText(TextButton, 'Search').hitTestable(),
        findsNothing,
      );
      expect(find.text('Home').hitTestable(), findsNothing);

      // Compact overlay keeps the fixed entries and vertical tab list. The
      // independent top bar is hidden in side mode, so the sidebar switch
      // lives in the floating nav capsule at the content's top-left corner
      // (`design-spec.md` §4) and opening the overlay is a tap on it.
      tester.view.physicalSize = const Size(600, 900);
      await tester.pumpAndSettle();
      final chrome = DesktopChromeScope.maybeRead(
        tester.element(find.byType(DesktopWorkspace)),
      )!;
      expect(find.byKey(DesktopFloatingNavCluster.clusterKey), findsOneWidget);
      expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
      await tester.tap(find.byKey(DesktopFloatingNavCluster.toggleKey));
      await tester.pumpAndSettle();
      expect(find.byKey(DesktopFloatingNavCluster.clusterKey), findsNothing);
      expect(find.byKey(const ValueKey('bookshelf-scrim')), findsOneWidget);
      expect(find.byType(VerticalTabList), findsOneWidget);
      expect(
        find.byKey(const ValueKey('vertical-tab-entry-favorites')),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('bookshelf-scrim')), findsNothing);
      expect(find.byKey(DesktopFloatingNavCluster.clusterKey), findsOneWidget);

      // Immersive reading hides both the sidebar and the vertical tab list.
      tester.view.physicalSize = const Size(1400, 900);
      await tester.pumpAndSettle();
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
      chrome.setReaderActions(null);
      await tester.pumpAndSettle();
      expect(find.byType(VerticalTabList), findsOneWidget);

      appdata.settings['workspaceTabBarPosition'] = 'top';
      await settleWorkspace(tester);
      expect(find.byType(WorkspaceTabStrip), findsOneWidget);
      expect(find.byType(VerticalTabList), findsNothing);
      expect(
        find.widgetWithText(TextButton, 'Search').hitTestable(),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'side mode keeps the favorites folder bar inside the page and falls back to the overlay selector when narrow',
    (tester) async {
      final tree = find.byWidgetPredicate(
        (w) => w is FavoritesFolderSidebar && !w.withAppbar,
      );
      final chooser = find.byWidgetPredicate(
        (w) => w is FavoritesFolderSidebar && w.withAppbar,
      );
      await pumpWorkspace(tester);
      expect(tree, findsOneWidget);
      expect(chooser, findsNothing);

      appdata.settings['workspaceTabBarPosition'] = 'side';
      await settleWorkspace(tester);
      // design-spec.md §7.5: the wide side-tab-bar layout keeps the folder bar
      // inside the page instead of an overlay selector.
      expect(tree, findsOneWidget);
      expect(chooser, findsNothing);
      for (final group in ['Local', 'Series', 'Network']) {
        expect(
          find.descendant(of: tree, matching: find.text(group)),
          findsOneWidget,
        );
      }
      // Collapsing a group works and is remembered by the shared state.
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
      await tester.tap(find.descendant(of: tree, matching: find.text('Local')));
      await tester.pump();
      // Selecting a folder updates the content and keeps the bar in place.
      await tester.tap(find.descendant(of: tree, matching: find.text('B')));
      await settleWorkspace(tester);
      expect(tree, findsOneWidget);
      expect(chooser, findsNothing);
      expect(find.byType(LocalFavoritesPage), findsOneWidget);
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
      expect(find.byType(LocalFavoritesPage), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('favorites-folder-bar-switch')),
      );
      await tester.pumpAndSettle();
      expect(chooser, findsOneWidget);

      // Switching back to top restores the persistent tree with shared state.
      tester.view.physicalSize = const Size(1400, 900);
      appdata.settings['workspaceTabBarPosition'] = 'top';
      await settleWorkspace(tester);
      expect(chooser, findsNothing);
      expect(tree, findsOneWidget);
      expect(
        tester
            .widget<LocalFavoritesPage>(find.byType(LocalFavoritesPage))
            .folder,
        'B',
      );
    },
  );

  testWidgets('the shell never renders the favorites-only sidebar switches', (
    tester,
  ) async {
    await pumpWorkspace(tester);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('favorites-sidebar-tree')),
        matching: find.text('A'),
      ),
    );
    await settleWorkspace(tester);
    final page = find.byType(LocalFavoritesPage);
    expect(page, findsOneWidget);

    // Both switches live in the favorites page header (`design-spec.md`
    // §7.5), where the favorites shell renders no switch of its own.
    expect(
      find.descendant(
        of: page,
        matching: find.byKey(const ValueKey('favorites-folder-bar-switch')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: page,
        matching: find.byKey(const ValueKey('favorites-view-filter-switch')),
      ),
      findsOneWidget,
    );

    void expectNoFavoritesSwitchIn(Finder container) {
      expect(
        find.descendant(
          of: container,
          matching: find.byTooltip('Toggle left sidebar'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: container,
          matching: find.byTooltip('Toggle right sidebar'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: container,
          matching: find.byTooltip('Only available on Favorites'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: container,
          matching: find.byTooltip('No sidebar on this page'),
        ),
        findsNothing,
      );
    }

    for (final position in ['top', 'side']) {
      appdata.settings['workspaceTabBarPosition'] = position;
      await settleWorkspace(tester);
      expectNoFavoritesSwitchIn(
        find.byKey(const ValueKey('window-frame-top-bar')),
      );
      expectNoFavoritesSwitchIn(
        find.byKey(const ValueKey('workspace-toolbar')),
      );
    }

    // The folded side-tab-bar capsule keeps only the bookshelf switch and
    // the history controls.
    final chrome = DesktopChromeScope.maybeRead(
      tester.element(find.byType(DesktopWorkspace)),
    )!;
    chrome.toggleBookshelf();
    await settleWorkspace(tester);
    final capsule = find.byKey(DesktopFloatingNavCluster.clusterKey);
    expect(capsule, findsOneWidget);
    expectNoFavoritesSwitchIn(capsule);
    expect(
      find.descendant(
        of: capsule,
        matching: find.byTooltip('Toggle bookshelf'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('favorites-folder-bar-switch')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Windows side mode keeps title bar controls in place and blank area drags or creates tabs',
    (tester) async {
      await pumpWorkspace(tester);
      final host = tester.state<DesktopWorkspaceState>(
        find.byType(DesktopWorkspace),
      );
      final topToggle = tester.getCenter(find.byTooltip('Toggle bookshelf'));
      final topBack = tester.getCenter(find.byTooltip('Back'));
      final topForward = tester.getCenter(find.byTooltip('Go forward'));

      appdata.settings['workspaceTabBarPosition'] = 'side';
      await settleWorkspace(tester);
      expect(find.byType(WorkspaceTabStrip), findsNothing);
      expect(tester.getCenter(find.byTooltip('Toggle bookshelf')), topToggle);
      expect(tester.getCenter(find.byTooltip('Back')), topBack);
      expect(tester.getCenter(find.byTooltip('Go forward')), topForward);

      final dragArea = find.descendant(
        of: find.byType(WindowFrame),
        matching: find.byType(WorkspaceWindowDragArea),
      );
      expect(dragArea, findsOneWidget);
      final rect = tester.getRect(dragArea);
      final blank = Offset(rect.right - 24, rect.center.dy);
      final initialCount = host.record.tabs.length;

      await tester.tapAt(blank);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(blank);
      await settleWorkspace(tester);
      expect(host.record.tabs, hasLength(initialCount + 1));
      expect(host.record.active!.current.kind, WorkspacePageKind.favorites);

      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('window_manager'),
        (call) async {
          calls.add(call.method);
          return false;
        },
      );
      workspaceTabPointerOver.value = false;
      await tester.dragFrom(blank, const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(calls.where((method) => method == 'startDragging'), hasLength(1));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'the left edge hot zone previews the fixed entries and vertical tab list in side mode',
    (tester) async {
      resetBookshelfPreview();
      addTearDown(resetBookshelfPreview);
      await pumpWorkspace(tester, bookshelfExpanded: false);
      appdata.settings['workspaceTabBarPosition'] = 'side';
      await settleWorkspace(tester);

      // Collapsed: nothing of the sidebar is mounted yet.
      expect(find.byType(VerticalTabList), findsNothing);
      final preview = find.byKey(const ValueKey('bookshelf-hover-preview'));
      expect(preview, findsNothing);
      final bodyLeft = tester
          .getTopLeft(find.byKey(const ValueKey('favorites-body')))
          .dx;

      final hotZone = find.byKey(const ValueKey('bookshelf-edge-hot-zone'));
      expect(hotZone, findsOneWidget);
      expect(tester.getSize(hotZone).width, AppSizes.sidebarEdgeHotZoneWidth);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(1200, 700));
      await tester.pump();

      final rect = tester.getRect(hotZone);
      await mouse.moveTo(Offset(rect.left + rect.width * 0.75, 450));
      await tester.pump();
      // Entering the hot zone only starts the debounce.
      expect(preview, findsNothing);

      await tester.pump(AppMotion.fast);
      expect(preview, findsOneWidget);
      expect(
        find.descendant(of: preview, matching: find.byType(VerticalTabList)),
        findsOneWidget,
      );
      for (final kind in [
        'search',
        'home',
        'favorites',
        'explore',
        'categories',
      ]) {
        expect(
          find.descendant(
            of: preview,
            matching: find.byKey(ValueKey('vertical-tab-entry-$kind')),
          ),
          findsOneWidget,
        );
      }

      // The preview floats: the content does not move, the preference stays
      // collapsed and no favorites tree appears in the panel.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('favorites-body'))).dx,
        bodyLeft,
      );
      expect(appdata.implicitData['bookshelfExpanded'], isFalse);
      // No favorites tree appears in the panel: the page owns that bar.
      expect(
        find.descendant(
          of: preview,
          matching: find.byKey(const ValueKey('favorites-sidebar-tree')),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the folded capsule leaves the favorites content header alone while the '
    'folder bar is expanded',
    (tester) async {
      await pumpWorkspace(tester, bookshelfExpanded: false);
      appdata.settings['workspaceTabBarPosition'] = 'side';
      await settleWorkspace(tester);

      // Folded bookshelf in the side tab bar form: the switch and history
      // controls sit in the capsule over the content's top-left corner.
      expect(find.byKey(DesktopFloatingNavCluster.clusterKey), findsOneWidget);

      // Open a real folder so the content header is the folder page's own.
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('favorites-sidebar-tree')),
          matching: find.text('A'),
        ),
      );
      await settleWorkspace(tester);
      expect(find.byType(LocalFavoritesPage), findsOneWidget);

      double bodyLeft() =>
          tester.getTopLeft(find.byKey(const ValueKey('favorites-body'))).dx;
      double contentYield() => tester
          .renderObject<RenderFloatingNavLeadingYield>(
            find.descendant(
              of: find.byType(LocalFavoritesPage),
              matching: find.byType(FloatingNavLeadingYield),
            ),
          )
          .yieldedWidth;
      final headerSwitch = find.byKey(
        const ValueKey('favorites-folder-bar-switch'),
      );
      // Linux wraps the shell in a virtual window frame, so the content's
      // leading edge sits a few pixels inside the window; measure from it.
      final contentLeft = tester.getTopLeft(find.byType(BookshelfWorkspace)).dx;
      double bodyOffset() => bodyLeft() - contentLeft;

      // The content pane starts after the expanded folder bar, which is past
      // the capsule's trailing edge, so its header yields nothing instead of
      // leaving an extra blank band (`design-spec.md` §4).
      expect(
        bodyOffset(),
        greaterThanOrEqualTo(AppSizes.floatingNavLeadingInset),
      );
      expect(contentYield(), 0);
      expect(tester.getRect(headerSwitch).left, bodyLeft() + AppSpacing.sm);

      // Folding the bar puts the content back on the leading edge, where the
      // header yields the capsule's whole inset again.
      await tester.tap(headerSwitch);
      await settleWorkspace(tester);
      expect(bodyOffset(), 0);
      expect(contentYield(), AppSizes.floatingNavLeadingInset);
      expect(
        tester.getRect(headerSwitch).left,
        contentLeft + AppSpacing.sm + AppSizes.floatingNavLeadingInset,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

void _noop() {}
