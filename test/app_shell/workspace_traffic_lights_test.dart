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
import 'package:venera_next/components/desktop_top_bar.dart';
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

void _noop() {}

Map<String, Object?> stateArgs(bool visible, List<Offset>? centers) => {
  'visible': visible,
  'centers': centers == null
      ? null
      : [
          for (final center in centers) {'x': center.dx, 'y': center.dy},
        ],
};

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
    Size viewSize = const Size(1400, 900),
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
    tester.view.physicalSize = viewSize;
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

  void expectLastState(
    List<MethodCall> calls,
    bool visible,
    List<Offset>? centers,
  ) {
    expect(calls, isNotEmpty);
    // Single atomic channel: every call is setTrafficLightsState with both
    // keys in one map; separate visibility/overlay calls cannot exist.
    expect(calls.map((c) => c.method).toSet(), {DesktopTrafficLights.method});
    expect(calls.last.method, 'setTrafficLightsState');
    expect(calls.last.arguments, stateArgs(visible, centers));
  }

  testWidgets(
    'macOS side mode overlays invisible native hit targets only while the '
    'sidebar surface is visible and shows self-drawn dots',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      final calls = await pumpShell(tester);
      expect(find.byType(WorkspaceTabStrip), findsNothing);
      expect(find.byKey(_headerKey), findsOneWidget);
      expect(find.byType(DesktopSidebarTrafficLights), findsOneWidget);
      const centers = DesktopSidebarHeader.trafficLightCenters;

      expectLastState(calls, true, centers);
      expect(
        callsOf(
          calls,
          'setTrafficLights'
          'Center',
        ),
        isEmpty,
      );

      // Collapsing to the floating capsule hides native hit targets too.
      await tester.tap(find.byKey(_toggleKey));
      await settleWorkspace(tester);
      expect(find.byKey(_headerKey), findsNothing);
      expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
      expectLastState(calls, false, null);

      // Edge hover preview brings dots and invisible native overlay back.
      final hotZone = find.byKey(const ValueKey('bookshelf-edge-hot-zone'));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(1200, 700));
      await tester.pump();
      final rect = tester.getRect(hotZone);
      await mouse.moveTo(Offset(rect.left + rect.width * 0.75, 450));
      await tester.pump();
      await tester.pump(AppMotion.fast);
      await tester.pumpAndSettle();
      expect(find.byKey(_previewKey), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(_previewKey),
          matching: find.byType(DesktopSidebarTrafficLights),
        ),
        findsOneWidget,
      );
      expectLastState(calls, true, centers);

      // Leaving the panel hides the preview dots and clears native overlay.
      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      await tester.pumpAndSettle();
      expect(find.byKey(_previewKey), findsNothing);
      expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
      expectLastState(calls, false, null);

      // Switching back to top tab bar restores native visible + no overlay.
      await setPosition(tester, 'top');
      expect(find.byType(WorkspaceTabStrip), findsOneWidget);
      expectLastState(calls, true, null);
      expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
      expect(calls.map((c) => c.method).toSet(), {DesktopTrafficLights.method});
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'macOS side mode starts hidden with a collapsed sidebar and restores '
    'native visibility and clears overlay on dispose',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      final calls = await pumpShell(tester, bookshelfExpanded: false);
      expect(find.byKey(_headerKey), findsNothing);
      expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
      expectLastState(calls, false, null);

      // Unmounting disposes with applyState(visible: true, centers: null).
      await tester.pumpWidget(const SizedBox());
      await settleSidebarWork(tester, () => appdata.writeImplicitData());
      expectLastState(calls, true, null);
      expect(calls.map((c) => c.method).toSet(), {DesktopTrafficLights.method});
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'macOS immersive reading hides native overlay and restores both when '
    'returning to non-immersive side header',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      late DesktopChromeController chrome;
      final calls = await pumpShell(
        tester,
        onChrome: (controller) => chrome = controller,
      );
      expect(find.byKey(_headerKey), findsOneWidget);
      expect(find.byType(DesktopSidebarTrafficLights), findsOneWidget);
      const centers = DesktopSidebarHeader.trafficLightCenters;
      expectLastState(calls, true, centers);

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
      expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
      expectLastState(calls, false, null);

      chrome.setReaderActions(null);
      await settleWorkspace(tester);
      expect(find.byKey(_headerKey), findsOneWidget);
      expect(find.byType(DesktopSidebarTrafficLights), findsOneWidget);
      expectLastState(calls, true, centers);
      expect(
        callsOf(
          calls,
          'setTrafficLights'
          'Center',
        ),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'macOS compact overlay shows native overlay with visible dots and hides '
    'it when the overlay closes',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      final calls = await pumpShell(
        tester,
        bookshelfExpanded: false,
        viewSize: const Size(600, 900),
      );
      const centers = DesktopSidebarHeader.trafficLightCenters;
      expect(find.byKey(_headerKey), findsNothing);
      expectLastState(calls, false, null);

      await tester.tap(find.byTooltip('Toggle bookshelf'));
      await settleWorkspace(tester);
      expect(find.byKey(_headerKey), findsOneWidget);
      expect(find.byType(DesktopSidebarTrafficLights), findsOneWidget);
      expectLastState(calls, true, centers);

      await tester.tap(find.byKey(_toggleKey));
      await settleWorkspace(tester);
      expect(find.byKey(_headerKey), findsNothing);
      expectLastState(calls, false, null);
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
