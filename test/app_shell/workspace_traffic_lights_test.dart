import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/app_shell/main_page.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';
import 'package:venera_next/components/bookshelf_preview.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/desktop_traffic_lights.dart';
import 'package:venera_next/components/window_frame.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/favorites/favorites_manager.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/opencc.dart';
import 'package:venera_next/routing/app_navigation.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;

const _headerKey = ValueKey('desktop-sidebar-header');
const _previewKey = ValueKey('bookshelf-hover-preview');
const _toggleKey = ValueKey('sidebar-header-toggle');
const _center = {'x': 26.0, 'y': 26.0};

void _noop() {}

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  setUp(() {
    resetBookshelfPreview();
    workspaceTabDragActive.value = false;
    workspaceTabPointerOver.value = false;
  });

  tearDown(resetBookshelfPreview);

  Future<void> settleWorkspace(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 400));
    await settleSidebarWork(tester, () => appdata.writeImplicitData());
    await tester.pumpAndSettle();
  }

  List<MethodCall> callsOf(List<MethodCall> calls, String method) =>
      calls.where((call) => call.method == method).toList();

  Future<List<MethodCall>> pumpShell(
    WidgetTester tester, {
    String position = 'side',
    bool bookshelfExpanded = true,
    void Function(DesktopChromeController controller)? onChrome,
  }) async {
    final nativeCalls = <MethodCall>[];
    final root = Directory.systemTemp.createTempSync('traffic-lights-');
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
    appdata.settings['workspaceTabBarPosition'] = position;
    appdata.implicitData.clear();
    appdata.implicitData['bookshelfExpanded'] = bookshelfExpanded;
    appdata.implicitData['favoriteFolder'] = {
      'name': 'Continuity',
      'isNetwork': false,
    };
    final manager = LocalFavoritesManager.independent();
    final history = HistoryManager.create();
    final chrome = DesktopChromeController();
    onChrome?.call(chrome);
    final navigator = GlobalKey<NavigatorState>();
    appNavigation.mainNavigatorKey = navigator;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (_) async => false,
    );
    messenger.setMockMethodCallHandler(DesktopTrafficLights.channel, (
      call,
    ) async {
      nativeCalls.add(call);
      return null;
    });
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
      messenger.setMockMethodCallHandler(
        const MethodChannel('window_manager'),
        null,
      );
      messenger.setMockMethodCallHandler(DesktopTrafficLights.channel, null);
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
    return nativeCalls;
  }

  Future<void> setPosition(WidgetTester tester, String value) async {
    appdata.settings['workspaceTabBarPosition'] = value;
    await settleWorkspace(tester);
  }

  testWidgets(
    'macOS side mode shows the native traffic lights while a sidebar surface '
    'owns them and hides them for the folded capsule',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      final calls = await pumpShell(tester);
      expect(find.byType(WorkspaceTabStrip), findsNothing);
      expect(find.byKey(_headerKey), findsOneWidget);

      List<MethodCall> visibility() =>
          callsOf(calls, DesktopTrafficLights.method);
      List<MethodCall> centers() =>
          callsOf(calls, DesktopTrafficLights.centerMethod);

      // The expanded sidebar header owns the native buttons: they are visible
      // and AppKit is asked to align the close button at (26, 26).
      expect(visibility().last.arguments, isTrue);
      expect(centers().last.arguments, _center);
      expect(centers().map((call) => call.arguments).toSet(), {_center});

      // Collapsing the pinned sidebar hands the controls to the floating
      // capsule: the native buttons hide and AppKit gets its placement back.
      await tester.tap(find.byKey(_toggleKey));
      await settleWorkspace(tester);
      expect(find.byKey(_headerKey), findsNothing);
      expect(visibility().last.arguments, isFalse);
      expect(centers().last.arguments, isNull);

      // Edge hover preview brings the sidebar surface — and with it the native
      // buttons and the aligned center — back.
      final hotZone = find.byKey(const ValueKey('bookshelf-edge-hot-zone'));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(1200, 700));
      await tester.pump();
      final rect = tester.getRect(hotZone);
      await mouse.moveTo(Offset(rect.left + rect.width * 0.75, 450));
      await tester.pump();
      expect(find.byKey(_previewKey), findsNothing);
      await tester.pump(AppMotion.fast);
      expect(find.byKey(_previewKey), findsOneWidget);
      expect(visibility().last.arguments, isTrue);
      expect(centers().last.arguments, _center);

      // Leaving the panel hides the preview and the buttons again.
      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      expect(find.byKey(_previewKey), findsNothing);
      expect(visibility().last.arguments, isFalse);
      expect(centers().last.arguments, isNull);

      // Switching back to the top tab bar shows the native buttons in AppKit's
      // own placement even though the sidebar stays collapsed.
      await setPosition(tester, 'top');
      expect(find.byType(WorkspaceTabStrip), findsOneWidget);
      expect(visibility().last.arguments, isTrue);
      expect(centers().last.arguments, isNull);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'macOS side mode starts hidden with a collapsed sidebar and keeps the top '
    'form visible regardless of sidebar state',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      final calls = await pumpShell(tester, bookshelfExpanded: false);
      expect(find.byKey(_headerKey), findsNothing);
      expect(
        callsOf(calls, DesktopTrafficLights.method).last.arguments,
        isFalse,
      );
      // No sidebar header ever mounted, so no center was requested.
      expect(callsOf(calls, DesktopTrafficLights.centerMethod), isEmpty);

      await setPosition(tester, 'top');
      expect(
        callsOf(calls, DesktopTrafficLights.method).last.arguments,
        isTrue,
      );
      expect(find.byType(WorkspaceTabStrip), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'macOS immersive reading hides the native traffic lights and restores '
    'them with the sidebar header when immersive ends',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      late DesktopChromeController chrome;
      final calls = await pumpShell(
        tester,
        onChrome: (controller) => chrome = controller,
      );
      expect(find.byKey(_headerKey), findsOneWidget);
      expect(
        callsOf(calls, DesktopTrafficLights.method).last.arguments,
        isTrue,
      );
      expect(
        callsOf(calls, DesktopTrafficLights.centerMethod).last.arguments,
        _center,
      );

      chrome.setReaderActions(
        const DesktopReaderActions(
          openSettings: _noop,
          openChapters: _noop,
          toggleThumbnails: _noop,
          immersive: true,
        ),
      );
      await settleWorkspace(tester);
      expect(find.byKey(_headerKey), findsNothing);
      expect(
        callsOf(calls, DesktopTrafficLights.method).last.arguments,
        isFalse,
      );
      expect(
        callsOf(calls, DesktopTrafficLights.centerMethod).last.arguments,
        isNull,
      );

      chrome.setReaderActions(null);
      await settleWorkspace(tester);
      expect(find.byKey(_headerKey), findsOneWidget);
      expect(
        callsOf(calls, DesktopTrafficLights.method).last.arguments,
        isTrue,
      );
      expect(
        callsOf(calls, DesktopTrafficLights.centerMethod).last.arguments,
        _center,
      );
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'non-macOS side mode never invokes the native traffic light channel',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.linux);
      final calls = await pumpShell(tester);
      expect(calls, isEmpty);

      await setPosition(tester, 'top');
      expect(calls, isEmpty);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );
}
