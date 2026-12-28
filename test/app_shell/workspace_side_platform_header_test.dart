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

  Finder trafficLightIn(Finder header, Key key) =>
      find.descendant(of: header, matching: find.byKey(key));

  List<MethodCall> callsOf(List<MethodCall> calls, String method) =>
      calls.where((call) => call.method == method).toList();

  /// Checks the Flutter-drawn macOS traffic lights against one sidebar panel:
  /// three flat 12px solid dots spaced 8px (52px group), 12px from the panel's
  /// top and leading edges, centered on the navigation controls' shared center
  /// line (`design-spec.md` §4, §8 E-20), with no native placement slot.
  void expectSidebarTrafficLights(
    WidgetTester tester, {
    required Finder header,
    required Rect panel,
  }) {
    expect(
      find.descendant(
        of: header,
        matching: find.byType(DesktopSidebarTrafficLights),
      ),
      findsOneWidget,
    );
    final group = find.descendant(
      of: header,
      matching: find.byType(DesktopSidebarTrafficLights),
    );
    expect(tester.getSize(group).width, 52);

    final toggle = headerControl(_toggleKey);
    final center = tester.getCenter(toggle).dy;
    expect(tester.getRect(toggle).left - panel.left, 80);
    expect(DesktopSidebarHeader.macOSNavControlsLeading, 80);

    final rects = <Rect>[];
    for (final (key, color, label) in <(Key, Color, String)>[
      (DesktopSidebarTrafficLights.closeKey, const Color(0xFFFF5F57), 'Close'),
      (
        DesktopSidebarTrafficLights.minimizeKey,
        const Color(0xFFFEBC2E),
        'Minimize',
      ),
      (DesktopSidebarTrafficLights.zoomKey, const Color(0xFF28C840), 'Zoom'),
    ]) {
      final dot = trafficLightIn(header, key);
      expect(dot, findsOneWidget);
      final rect = tester.getRect(dot);
      rects.add(rect);
      expect(rect.size, const Size(12, 12));
      expect(rect.top - panel.top, AppSizes.trafficLightLeadingInset);
      expect(rect.top - panel.top, 12);
      expect(rect.center.dy, center);
      expect(rect.center.dy - panel.top, 18);
      final box =
          tester
                  .widget<DecoratedBox>(
                    find.descendant(
                      of: dot,
                      matching: find.byType(DecoratedBox),
                    ),
                  )
                  .decoration
              as BoxDecoration;
      expect(box.color, color);
      expect(box.shape, BoxShape.circle);
      expect(box.gradient, isNull);
      expect(box.border, isNull);
      expect(box.boxShadow, isNull);
      final semantics = tester.widget<Semantics>(
        find.descendant(of: dot, matching: find.byType(Semantics)).first,
      );
      expect(semantics.properties.button, isTrue);
      expect(semantics.properties.label, label);
      expect(
        find.descendant(of: dot, matching: find.byType(Tooltip)),
        findsNothing,
      );
      expect(
        find.descendant(of: header, matching: find.byTooltip(label)),
        findsNothing,
      );
    }
    expect(rects[0].left - panel.left, 12);
    expect(rects[1].left - rects[0].right, AppSizes.trafficLightSpacing);
    expect(rects[2].left - rects[1].right, AppSizes.trafficLightSpacing);
    expect(rects[2].right - panel.left, 64);
    // Panel sits at window (8, 8): centers are (26, 26), (46, 26), (66, 26).
    expect(rects[0].center, Offset(panel.left + 18, panel.top + 18));
    expect(rects[1].center, Offset(panel.left + 38, panel.top + 18));
    expect(rects[2].center, Offset(panel.left + 58, panel.top + 18));
    for (final key in const [_toggleKey, _backKey, _forwardKey, _refreshKey]) {
      expect(tester.getCenter(headerControl(key)).dy, center);
    }

    // The native placeholder slot is gone; only trailing blank area drags.
    expect(
      find.descendant(
        of: header,
        matching: find.byKey(
          const ValueKey(
            'sidebar-traffic-lights-'
            'slot',
          ),
        ),
      ),
      findsNothing,
    );
    expect(
      find.descendant(of: header, matching: find.byType(DragToMoveArea)),
      findsOneWidget,
    );
  }

  void expectNoSidebarTrafficLights(Finder header) {
    expect(
      find.descendant(
        of: header,
        matching: find.byType(DesktopSidebarTrafficLights),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: header,
        matching: find.byKey(
          const ValueKey(
            'sidebar-traffic-lights-'
            'slot',
          ),
        ),
      ),
      findsNothing,
    );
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

        expect(
          find.byKey(
            const ValueKey(
              'sidebar-traffic-lights-'
              'slot',
            ),
          ),
          findsNothing,
        );
        if (platform == TargetPlatform.macOS) {
          // Only the trailing blank area drags the window; macOS draws its
          // own flat dots on the left.
          expect(headerDragAreas, findsOneWidget);
          expectSidebarTrafficLights(
            tester,
            header: find.byKey(_headerKey),
            panel: panel,
          );
          expect(
            tester.getRect(headerControl(_toggleKey)).left - workspaceRect.left,
            8 + 80,
          );
        } else {
          expect(headerDragAreas, findsOneWidget);
          expectNoSidebarTrafficLights(find.byKey(_headerKey));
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
        expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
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
        // The folded capsule never draws window buttons or traffic dots.
        expect(
          find.byKey(
            const ValueKey(
              'sidebar-traffic-lights-'
              'slot',
            ),
          ),
          findsNothing,
        );
        expect(find.byType(DesktopSidebarTrafficLights), findsNothing);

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
        await tester.pumpAndSettle();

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
          findsOneWidget,
        );
        final previewPanel = tester.getRect(
          find.descendant(
            of: preview,
            matching: find.byKey(const ValueKey('bookshelf-sidebar-panel')),
          ),
        );
        if (platform == TargetPlatform.macOS) {
          expectSidebarTrafficLights(
            tester,
            header: previewHeader,
            panel: previewPanel,
          );
        } else {
          expectNoSidebarTrafficLights(previewHeader);
        }

        await mouse.moveTo(const Offset(1200, 700));
        await tester.pump();
        await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
        await tester.pumpAndSettle();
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
          find.byKey(
            const ValueKey(
              'sidebar-traffic-lights-'
              'slot',
            ),
          ),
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
    'macOS side tab bar overlays invisible native hit targets only while the '
    'sidebar surface is visible and restores native at top form',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      final nativeCalls = <MethodCall>[];
      final chrome = await pumpSideWorkspace(
        tester,
        position: 'side',
        nativeCalls: nativeCalls,
      );

      final panel = tester.getRect(
        find.byKey(const ValueKey('bookshelf-sidebar-panel')),
      );
      final headerRect = tester.getRect(find.byKey(_headerKey));
      expect(panel.top, AppSpacing.sm);
      expect(panel.left, AppSpacing.sm);
      expect(headerRect.top, panel.top);
      expectSidebarTrafficLights(
        tester,
        header: find.byKey(_headerKey),
        panel: panel,
      );
      // Window-content centers (26,26), (46,26), (66,26).
      for (final (key, dx) in const [
        (DesktopSidebarTrafficLights.closeKey, 26.0),
        (DesktopSidebarTrafficLights.minimizeKey, 46.0),
        (DesktopSidebarTrafficLights.zoomKey, 66.0),
      ]) {
        expect(tester.getCenter(find.byKey(key)), Offset(dx, 26));
      }

      void expectLastState(bool visible, List<Offset>? centers) {
        expect(nativeCalls, isNotEmpty);
        // Atomic-only: no separate visibility or overlay calls ever occur.
        expect(nativeCalls.map((call) => call.method).toSet(), {
          DesktopTrafficLights.method,
        });
        expect(nativeCalls.last.method, 'setTrafficLightsState');
        expect(nativeCalls.last.arguments, stateArgs(visible, centers));
      }

      expectLastState(true, DesktopSidebarHeader.trafficLightCenters);
      expect(
        callsOf(
          nativeCalls,
          'setTrafficLights'
          'Center',
        ),
        isEmpty,
      );
      // Expanded sidebar surface: visible native hit layer over 3 dot centers.
      expectLastState(true, DesktopSidebarHeader.trafficLightCenters);

      // Collapsing to the floating capsule: dots leave, native hides & clears.
      await tester.tap(headerControl(_toggleKey));
      await settleWorkspace(tester);
      expect(find.byKey(_headerKey), findsNothing);
      expect(find.byKey(_floatingClusterKey), findsOneWidget);
      expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
      expectLastState(false, null);

      // Hover preview: dots and the invisible native overlay both return.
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
      final previewHeader = find.descendant(
        of: find.byKey(_previewKey),
        matching: find.byKey(_headerKey),
      );
      expect(tester.getRect(previewHeader).top, AppSpacing.sm);
      expectSidebarTrafficLights(
        tester,
        header: previewHeader,
        panel: tester.getRect(
          find.descendant(
            of: find.byKey(_previewKey),
            matching: find.byKey(const ValueKey('bookshelf-sidebar-panel')),
          ),
        ),
      );
      expectLastState(true, DesktopSidebarHeader.trafficLightCenters);

      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      await tester.pumpAndSettle();
      expect(find.byKey(_previewKey), findsNothing);
      expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
      expectLastState(false, null);

      // Immersive reading never shows dots and hides native + clears overlay.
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
      expectLastState(false, null);
      chrome.setReaderActions(null);
      await settleWorkspace(tester);

      // Returning to top form restores native default visibility, no overlay.
      await setPosition(tester, 'top');
      expect(find.byKey(_headerKey), findsNothing);
      expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
      expectLastState(true, null);
      expect(
        callsOf(
          nativeCalls,
          'setTrafficLights'
          'Center',
        ),
        isEmpty,
      );
      expect(nativeCalls.map((call) => call.method).toSet(), {
        DesktopTrafficLights.method,
      });
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
