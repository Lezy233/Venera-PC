import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/app_shell/main_page.dart';
import 'package:venera_next/app_shell/workspace/vertical_tab_list.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';
import 'package:venera_next/components/bookshelf_preview.dart';
import 'package:venera_next/components/bookshelf_workspace.dart';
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
import 'package:window_manager/window_manager.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;

const _topBarKey = ValueKey('window-frame-top-bar');
const _headerKey = ValueKey('desktop-sidebar-header');
const _previewKey = ValueKey('bookshelf-hover-preview');
const _toggleKey = ValueKey('sidebar-header-toggle');
const _backKey = ValueKey('sidebar-header-back');
const _forwardKey = ValueKey('sidebar-header-forward');
const _refreshKey = ValueKey('sidebar-header-refresh');
const _floatingClusterKey = DesktopFloatingNavCluster.clusterKey;
const _floatingToggleKey = DesktopFloatingNavCluster.toggleKey;
const _floatingBackKey = DesktopFloatingNavCluster.backKey;
const _floatingForwardKey = DesktopFloatingNavCluster.forwardKey;
const _floatingRefreshKey = DesktopFloatingNavCluster.refreshKey;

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

  Future<DesktopChromeController> pumpSideWorkspace(
    WidgetTester tester, {
    String position = 'top',
    bool bookshelfExpanded = true,
    List<MethodCall>? nativeCalls,
  }) async {
    final root = Directory.systemTemp.createTempSync('side-platform-header-');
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
    final navigator = GlobalKey<NavigatorState>();
    appNavigation.mainNavigatorKey = navigator;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (_) async => false,
    );
    if (nativeCalls != null) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        DesktopTrafficLights.channel,
        (call) async {
          nativeCalls.add(call);
          return null;
        },
      );
    }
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
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        DesktopTrafficLights.channel,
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
    return chrome;
  }

  Future<void> setPosition(WidgetTester tester, String value) async {
    appdata.settings['workspaceTabBarPosition'] = value;
    await settleWorkspace(tester);
  }

  Finder headerControl(Key key) =>
      find.descendant(of: find.byKey(_headerKey), matching: find.byKey(key));

  Finder topBarControl(Finder finder) =>
      find.descendant(of: find.byKey(_topBarKey), matching: finder);

  Finder trafficLightSlotIn(Finder header) => find.descendant(
    of: header,
    matching: find.byKey(const ValueKey('sidebar-traffic-lights-slot')),
  );

  List<MethodCall> callsOf(List<MethodCall> calls, String method) =>
      calls.where((call) => call.method == method).toList();

  /// Checks one macOS sidebar panel against the native traffic lights AppKit
  /// moves into it (`design-spec.md` §4, §7.1): a 68px drag slot plus one
  /// `AppSpacing.md` gap keeps the navigation controls at 80 inside the panel,
  /// and the header's own centre line (8 + 18 = 26) is where the native close
  /// button's centre is asked to land. The shell itself draws no window
  /// buttons.
  void expectNativeTrafficLightsSlot(
    WidgetTester tester, {
    required Finder header,
    required Rect panel,
  }) {
    final slot = trafficLightSlotIn(header);
    expect(slot, findsOneWidget);
    expect(tester.widget(slot), isA<DragToMoveArea>());
    final slotRect = tester.getRect(slot);
    expect(slotRect.left - panel.left, 0);
    expect(slotRect.width, AppSizes.macTrafficLightsWidth);
    expect(slotRect.width, 68);
    expect(slotRect.top, panel.top);

    // 68 slot + 12 gap = navigation controls start 80 into the panel.
    final toggle = headerControl(_toggleKey);
    expect(
      tester.getRect(toggle).left - panel.left,
      DesktopSidebarHeader.macOSNavControlsLeading,
    );
    expect(DesktopSidebarHeader.macOSNavControlsLeading, 80);
    expect(tester.getRect(toggle).left - slotRect.right, AppSpacing.md);

    // Panel inset 8 + header centre 18 = 26, the requested native centre line.
    final center = tester.getCenter(toggle).dy;
    expect(center - panel.top, 18);
    expect(center, AppSpacing.sm + DesktopSidebarHeader.controlCenterY);
    expect(center, 26);
    expect(
      DesktopSidebarHeader.nativeTrafficLightsCenter,
      const Offset(26, 26),
    );
    expect(AppSizes.trafficLightSize, 12);
    expect(AppSizes.trafficLightLeadingInset, 12);
    for (final key in const [_toggleKey, _backKey, _forwardKey, _refreshKey]) {
      expect(tester.getCenter(headerControl(key)).dy, center);
    }

    // No self-drawn dots or fake window buttons in the header.
    for (final label in const ['Close', 'Minimize', 'Zoom']) {
      expect(
        find.descendant(of: header, matching: find.byTooltip(label)),
        findsNothing,
      );
    }
    for (final key in const [
      ValueKey('sidebar-traffic-light-close'),
      ValueKey('sidebar-traffic-light-minimize'),
      ValueKey('sidebar-traffic-light-zoom'),
    ]) {
      expect(
        find.descendant(of: header, matching: find.byKey(key)),
        findsNothing,
      );
    }
  }

  /// Linux keeps its own window buttons: the header reserves no slot and asks
  /// native code for nothing.
  void expectNoNativeTrafficLightsSlot(Finder header) {
    expect(trafficLightSlotIn(header), findsNothing);
    for (final label in const ['Close', 'Minimize', 'Zoom']) {
      expect(
        find.descendant(of: header, matching: find.byTooltip(label)),
        findsNothing,
      );
    }
  }

  for (final platform in const [TargetPlatform.macOS, TargetPlatform.linux]) {
    testWidgets(
      '${platform.name} side mode hides the top bar and moves controls into '
      'the sidebar header, restoring the top bar in top mode',
      (tester) async {
        expect(debugDefaultTargetPlatformOverride, platform);
        await pumpSideWorkspace(tester);
        final page = tester.element(find.byType(MainPage));

        // Top mode is unchanged: the independent top bar reserves its height
        // and holds the shell controls.
        expect(find.byKey(_topBarKey), findsOneWidget);
        expect(find.byKey(_headerKey), findsNothing);
        expect(find.byType(WorkspaceTabStrip), findsOneWidget);
        expect(find.byType(VerticalTabList), findsNothing);
        expect(MediaQuery.paddingOf(page).top, AppSizes.titleBarHeight);
        expect(
          topBarControl(find.byTooltip('Toggle bookshelf')),
          findsOneWidget,
        );
        expect(topBarControl(find.byTooltip('Back')), findsOneWidget);
        expect(topBarControl(find.byTooltip('Go forward')), findsOneWidget);
        final topModeY = tester.getTopLeft(find.byType(BookshelfWorkspace)).dy;

        await setPosition(tester, 'side');

        // Side mode on macOS/Linux: no independent top bar, no top padding;
        // the sidebar header carries the controls and drag region instead.
        expect(find.byKey(_topBarKey), findsNothing);
        expect(find.byKey(_headerKey), findsOneWidget);
        expect(find.byType(WorkspaceTabStrip), findsNothing);
        expect(find.byType(VerticalTabList), findsOneWidget);
        expect(MediaQuery.paddingOf(page).top, 0);
        expect(
          tester.getTopLeft(find.byType(BookshelfWorkspace)).dy,
          topModeY - AppSizes.titleBarHeight,
        );
        expect(
          tester.getSize(find.byKey(_headerKey)).height,
          AppSizes.titleBarHeight,
        );
        // Every form keeps the sidebar panel inset on all four sides, so the
        // 36-high header row starts 8px into the window and its controls
        // center at 8 + 18 = 26 (`design-spec.md` §4, §7.1).
        final workspaceRect = tester.getRect(find.byType(BookshelfWorkspace));
        final workspaceTop = workspaceRect.top;
        final panel = tester.getRect(
          find.byKey(const ValueKey('bookshelf-sidebar-panel')),
        );
        expect(panel.top - workspaceTop, AppSpacing.sm);
        expect(panel.left - workspaceRect.left, AppSpacing.sm);
        final headerRect = tester.getRect(find.byKey(_headerKey));
        expect(headerRect.top, panel.top);
        expect(headerRect.top - workspaceTop, AppSpacing.sm);
        final controlCenter = tester.getCenter(headerControl(_toggleKey)).dy;
        expect(
          controlCenter - headerRect.top,
          DesktopSidebarHeader.controlCenterY,
        );
        expect(controlCenter - workspaceTop, AppSpacing.sm + 18);
        expect(
          controlCenter - workspaceTop,
          AppSpacing.sm + AppSizes.titleBarHeight / 2,
        );
        expect(headerControl(_toggleKey), findsOneWidget);
        expect(headerControl(_backKey), findsOneWidget);
        expect(headerControl(_forwardKey), findsOneWidget);
        expect(headerControl(_refreshKey), findsOneWidget);
        expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.byTooltip('Go forward'), findsOneWidget);
        expect(find.byTooltip('Refresh'), findsOneWidget);

        // The header's remaining blank area stays a drag region.
        final headerDragAreas = find.descendant(
          of: find.byKey(_headerKey),
          matching: find.byType(DragToMoveArea),
        );

        if (platform == TargetPlatform.macOS) {
          // The macOS native slot drags the window too, so the header carries
          // the slot plus the trailing blank area.
          expect(headerDragAreas, findsNWidgets(2));
          expectNativeTrafficLightsSlot(
            tester,
            header: find.byKey(_headerKey),
            panel: panel,
          );
        } else {
          // Linux reserves no native button slot: one drag area and the
          // navigation controls sit at the panel's own inset.
          expect(headerDragAreas, findsOneWidget);
          expectNoNativeTrafficLightsSlot(find.byKey(_headerKey));
          expect(
            tester.getRect(headerControl(_toggleKey)).left - panel.left,
            AppSpacing.sm,
          );
        }

        // Switching back restores the top bar and its reserved height.
        await setPosition(tester, 'top');
        expect(find.byKey(_topBarKey), findsOneWidget);
        expect(find.byKey(_headerKey), findsNothing);
        expect(find.byType(WorkspaceTabStrip), findsOneWidget);
        expect(find.byType(VerticalTabList), findsNothing);
        expect(MediaQuery.paddingOf(page).top, AppSizes.titleBarHeight);
        expect(tester.getTopLeft(find.byType(BookshelfWorkspace)).dy, topModeY);
        expect(
          topBarControl(find.byTooltip('Toggle bookshelf')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '${platform.name} side mode keeps the collapsed controls in the '
      'floating capsule and moves them into the sidebar header on preview',
      (tester) async {
        expect(debugDefaultTargetPlatformOverride, platform);
        await pumpSideWorkspace(
          tester,
          position: 'side',
          bookshelfExpanded: false,
        );

        expect(find.byKey(_topBarKey), findsNothing);
        expect(find.byKey(_headerKey), findsNothing);
        expect(find.byType(VerticalTabList), findsNothing);
        // Folded side tab bar: the switch and history controls stay reachable
        // in the floating capsule at the content's top-left corner
        // (`design-spec.md` §4), never in the hidden sidebar header.
        expect(find.byKey(_floatingClusterKey), findsOneWidget);
        expect(find.byKey(_floatingToggleKey), findsOneWidget);
        expect(find.byKey(_floatingBackKey), findsOneWidget);
        expect(find.byKey(_floatingForwardKey), findsOneWidget);
        expect(find.byKey(_floatingRefreshKey), findsOneWidget);
        expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.byTooltip('Go forward'), findsOneWidget);
        expect(find.byTooltip('Refresh'), findsOneWidget);
        // The folded capsule never draws window buttons of its own.
        expect(
          find.byKey(const ValueKey('sidebar-traffic-lights-slot')),
          findsNothing,
        );

        final hotZone = find.byKey(const ValueKey('bookshelf-edge-hot-zone'));
        expect(hotZone, findsOneWidget);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: const Offset(1200, 700));
        await tester.pump();

        final rect = tester.getRect(hotZone);
        await mouse.moveTo(Offset(rect.left + rect.width * 0.75, 450));
        await tester.pump();
        expect(find.byKey(_previewKey), findsNothing);
        await tester.pump(AppMotion.fast);

        final preview = find.byKey(_previewKey);
        expect(preview, findsOneWidget);
        // The preview owns the controls now, so the capsule steps aside
        // instead of duplicating them.
        expect(find.byKey(_floatingClusterKey), findsNothing);
        expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.byTooltip('Go forward'), findsOneWidget);
        expect(find.byTooltip('Refresh'), findsOneWidget);
        final previewHeader = find.descendant(
          of: preview,
          matching: find.byKey(_headerKey),
        );
        expect(previewHeader, findsOneWidget);
        expect(
          find.descendant(of: previewHeader, matching: find.byKey(_toggleKey)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: previewHeader, matching: find.byKey(_backKey)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: previewHeader, matching: find.byKey(_forwardKey)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: previewHeader, matching: find.byKey(_refreshKey)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: previewHeader,
            matching: find.byType(DragToMoveArea),
          ),
          findsNWidgets(platform == TargetPlatform.macOS ? 2 : 1),
        );
        final previewPanel = tester.getRect(
          find.descendant(
            of: preview,
            matching: find.byKey(const ValueKey('bookshelf-sidebar-panel')),
          ),
        );
        if (platform == TargetPlatform.macOS) {
          expectNativeTrafficLightsSlot(
            tester,
            header: previewHeader,
            panel: previewPanel,
          );
        } else {
          expectNoNativeTrafficLightsSlot(previewHeader);
        }

        await mouse.moveTo(const Offset(1200, 700));
        await tester.pump();
        await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
        expect(preview, findsNothing);
        expect(find.byKey(_headerKey), findsNothing);
        // Closed preview hands the controls back to the floating capsule,
        // which reserves no header slot.
        expect(find.byKey(_floatingClusterKey), findsOneWidget);
        expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.byTooltip('Go forward'), findsOneWidget);
        expect(find.byTooltip('Refresh'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('sidebar-traffic-lights-slot')),
          findsNothing,
        );
        expect(find.byKey(_topBarKey), findsNothing);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets(
    'Windows side mode keeps the existing top bar without duplicating '
    'sidebar header controls',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.windows);
      await pumpSideWorkspace(tester);
      final page = tester.element(find.byType(MainPage));
      final topModeY = tester.getTopLeft(find.byType(BookshelfWorkspace)).dy;

      // Top mode also remains unchanged on Windows.
      expect(find.byKey(_topBarKey), findsOneWidget);
      expect(find.byKey(_headerKey), findsNothing);
      expect(MediaQuery.paddingOf(page).top, AppSizes.titleBarHeight);

      await setPosition(tester, 'side');

      expect(find.byKey(_topBarKey), findsOneWidget);
      expect(find.byKey(_headerKey), findsNothing);
      expect(find.byType(WorkspaceTabStrip), findsNothing);
      expect(find.byType(VerticalTabList), findsOneWidget);
      expect(MediaQuery.paddingOf(page).top, AppSizes.titleBarHeight);
      expect(tester.getTopLeft(find.byType(BookshelfWorkspace)).dy, topModeY);
      expect(topBarControl(find.byTooltip('Toggle bookshelf')), findsOneWidget);
      expect(topBarControl(find.byTooltip('Back')), findsOneWidget);
      expect(topBarControl(find.byTooltip('Go forward')), findsOneWidget);
      expect(
        topBarControl(find.byType(WorkspaceWindowDragArea)),
        findsOneWidget,
      );
      expect(find.byType(WindowButton), findsNWidgets(3));
      expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byTooltip('Go forward'), findsOneWidget);

      await setPosition(tester, 'top');
      expect(find.byKey(_topBarKey), findsOneWidget);
      expect(find.byKey(_headerKey), findsNothing);
      expect(find.byType(WorkspaceTabStrip), findsOneWidget);
      expect(find.byType(VerticalTabList), findsNothing);
      expect(MediaQuery.paddingOf(page).top, AppSizes.titleBarHeight);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'macOS side tab bar shows the native traffic lights at the header center '
    'line and hands them back on the top form',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      final nativeCalls = <MethodCall>[];
      await pumpSideWorkspace(
        tester,
        position: 'side',
        nativeCalls: nativeCalls,
      );

      // `design-spec.md` §4, §7.1: the panel keeps its `AppSpacing.sm` inset
      // on all four sides, so the 36-high header row starts 8px into the
      // window and its controls center at 8 + 18 = 26 — the same line the
      // native close button is asked to land on. AppKit owns the buttons
      // themselves; the shell draws no dots and never clicks them on its own.
      final panel = tester.getRect(
        find.byKey(const ValueKey('bookshelf-sidebar-panel')),
      );
      final headerRect = tester.getRect(find.byKey(_headerKey));
      expect(panel.top, AppSpacing.sm);
      expect(headerRect.top, AppSpacing.sm);
      expect(headerRect.top, panel.top);
      expect(headerRect.height, AppSizes.titleBarHeight);
      final toggle = headerControl(_toggleKey);
      final back = headerControl(_backKey);
      final forward = headerControl(_forwardKey);
      final refresh = headerControl(_refreshKey);
      for (final control in [toggle, back, forward, refresh]) {
        expect(control, findsOneWidget);
        expect(
          tester.getSize(control),
          const Size(AppSizes.navControlWidth, AppSizes.floatingNavHeight),
        );
      }
      final center = tester.getCenter(toggle).dy;
      expect(center, AppSpacing.sm + 18);
      expect(center, AppSpacing.sm + DesktopSidebarHeader.controlCenterY);
      expect(center - headerRect.top, 18);
      expect(center - headerRect.top, DesktopSidebarHeader.controlCenterY);
      expect(tester.getCenter(back).dy, center);
      expect(tester.getCenter(forward).dy, center);
      expect(tester.getCenter(refresh).dy, center);
      expectNativeTrafficLightsSlot(
        tester,
        header: find.byKey(_headerKey),
        panel: panel,
      );

      // The sidebar surface owns the native buttons: they are shown and asked
      // to sit at the header's center line.
      List<MethodCall> visibility() =>
          callsOf(nativeCalls, DesktopTrafficLights.method);
      List<MethodCall> centers() =>
          callsOf(nativeCalls, DesktopTrafficLights.centerMethod);
      expect(nativeCalls.map((call) => call.method).toSet(), {
        DesktopTrafficLights.method,
        DesktopTrafficLights.centerMethod,
      });
      expect(visibility().last.arguments, isTrue);
      expect(centers().last.arguments, {'x': 26.0, 'y': 26.0});
      expect(centers().map((call) => call.arguments).toSet(), {
        {'x': 26.0, 'y': 26.0},
      });

      // Collapsing the sidebar hands the controls to the floating capsule: the
      // header leaves, so the buttons are hidden and handed back to AppKit.
      await tester.tap(headerControl(_toggleKey));
      await settleWorkspace(tester);
      expect(find.byKey(_headerKey), findsNothing);
      expect(find.byKey(_floatingClusterKey), findsOneWidget);
      expect(visibility().last.arguments, isFalse);
      expect(centers().last.arguments, isNull);

      // The hover preview mounts the header again with the same panel inset,
      // so the buttons come back at the target center.
      final hotZone = find.byKey(const ValueKey('bookshelf-edge-hot-zone'));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(1200, 700));
      await tester.pump();
      final rect = tester.getRect(hotZone);
      await mouse.moveTo(Offset(rect.left + rect.width * 0.75, 450));
      await tester.pump();
      await tester.pump(AppMotion.fast);
      expect(find.byKey(_previewKey), findsOneWidget);
      final previewHeader = find.descendant(
        of: find.byKey(_previewKey),
        matching: find.byKey(_headerKey),
      );
      expect(tester.getRect(previewHeader).top, AppSpacing.sm);
      expect(visibility().last.arguments, isTrue);
      expect(centers().last.arguments, {'x': 26.0, 'y': 26.0});
      expectNativeTrafficLightsSlot(
        tester,
        header: previewHeader,
        panel: tester.getRect(
          find.descendant(
            of: find.byKey(_previewKey),
            matching: find.byKey(const ValueKey('bookshelf-sidebar-panel')),
          ),
        ),
      );

      // Dismissing the preview hides the buttons again and clears the target.
      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      expect(find.byKey(_previewKey), findsNothing);
      expect(visibility().last.arguments, isFalse);
      expect(centers().last.arguments, isNull);

      // The merged top bar form restores the native buttons at AppKit's own
      // placement and keeps no self-drawn dots anywhere.
      await setPosition(tester, 'top');
      expect(find.byKey(_headerKey), findsNothing);
      expect(
        find.byKey(const ValueKey('sidebar-traffic-lights-slot')),
        findsNothing,
      );
      expect(visibility().last.arguments, isTrue);
      expect(centers().last.arguments, isNull);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
