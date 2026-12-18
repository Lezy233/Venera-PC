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
    'favorites page shows the narrow group selector in side mode and returns to content',
    (tester) async {
      await pumpWorkspace(tester);
      expect(
        find.byWidgetPredicate(
          (w) => w is FavoritesFolderSidebar && !w.withAppbar,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is FavoritesFolderSidebar && w.withAppbar,
        ),
        findsNothing,
      );

      appdata.settings['workspaceTabBarPosition'] = 'side';
      await settleWorkspace(tester);
      final chooser = find.byWidgetPredicate(
        (w) => w is FavoritesFolderSidebar && w.withAppbar,
      );
      expect(chooser, findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is FavoritesFolderSidebar && !w.withAppbar,
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: chooser, matching: find.text('Local')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: chooser, matching: find.text('Series')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: chooser, matching: find.text('Network')),
        findsOneWidget,
      );
      // Collapsing a group works and is remembered by the shared state.
      await tester.tap(
        find.descendant(of: chooser, matching: find.text('Local')),
      );
      await tester.pump();
      expect(
        tester
            .widget<FavoritesFolderSidebar>(chooser)
            .sections!
            .expanded(FavoriteSidebarSection.local),
        isFalse,
      );
      expect(
        find.descendant(of: chooser, matching: find.text('A')),
        findsNothing,
      );
      await tester.tap(
        find.descendant(of: chooser, matching: find.text('Local')),
      );
      await tester.pump();
      // Selecting a folder updates content and closes the selector.
      await tester.tap(find.descendant(of: chooser, matching: find.text('B')));
      await settleWorkspace(tester);
      expect(chooser, findsNothing);
      expect(find.byType(LocalFavoritesPage), findsOneWidget);
      expect(
        tester
            .widget<LocalFavoritesPage>(find.byType(LocalFavoritesPage))
            .folder,
        'B',
      );
      expect(find.byTooltip('Folders'), findsOneWidget);

      // The Folders entry reopens the selector; CloseButton returns to content.
      await tester.tap(find.byTooltip('Folders'));
      await settleWorkspace(tester);
      expect(chooser, findsOneWidget);
      await tester.tap(
        find.descendant(of: chooser, matching: find.byType(CloseButton)),
      );
      await settleWorkspace(tester);
      expect(chooser, findsNothing);
      expect(find.byType(LocalFavoritesPage), findsOneWidget);

      // Switching back to top restores the persistent tree with shared state.
      appdata.settings['workspaceTabBarPosition'] = 'top';
      await settleWorkspace(tester);
      expect(chooser, findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is FavoritesFolderSidebar && !w.withAppbar,
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<LocalFavoritesPage>(find.byType(LocalFavoritesPage))
            .folder,
        'B',
      );
    },
  );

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
      expect(
        find.byKey(const ValueKey('favorites-sidebar-tree')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

void _noop() {}
