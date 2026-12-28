import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/bookshelf_preview.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/desktop_top_bar.dart';
import 'package:venera_next/components/desktop_traffic_lights.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:window_manager/window_manager.dart';

void main() {
  testWidgets(
    'shell nav controls keep only the bookshelf switch and history even when '
    'favorites registers both sidebars',
    (tester) async {
      var lefts = 0, rights = 0;
      final chrome = DesktopChromeController()
        ..setFavoritesActive(true)
        ..setLeftSidebar(available: true, expanded: true, toggle: () => lefts++)
        ..setRightSidebar(
          available: true,
          expanded: false,
          toggle: () => rights++,
        )
        ..setBookshelf(toggle: () {}, expanded: true);
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        DesktopChromeScope(
          controller: chrome,
          child: const MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  height: AppSizes.floatingNavHeight,
                  child: DesktopWorkspaceNavControls(),
                ),
              ),
            ),
          ),
        ),
      );

      // design-spec.md §7.5: the favorites-only sidebar switches live in the
      // favorites page header, so the shell nav controls never render them.
      expect(find.byTooltip('Toggle left sidebar'), findsNothing);
      expect(find.byTooltip('Toggle right sidebar'), findsNothing);
      expect(find.byTooltip('Only available on Favorites'), findsNothing);
      expect(find.byTooltip('No sidebar on this page'), findsNothing);
      expect(find.byType(Image), findsNothing);
      expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byTooltip('Go forward'), findsOneWidget);
      expect(find.byTooltip('Refresh'), findsOneWidget);

      // The chrome callbacks stay registered for the View menu and the
      // Ctrl+B / Ctrl+Shift+B shortcuts.
      chrome.toggleLeftSidebar();
      chrome.toggleRightSidebar();
      expect([lefts, rights], [1, 1]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('search box accepts text and reports the query', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final chrome = DesktopChromeController();
    addTearDown(chrome.dispose);
    final queries = <String>[];
    chrome.setFavoritesActive(true);
    chrome.setFavoritesSearchQuery(queries.add);

    await tester.pumpWidget(
      DesktopChromeScope(
        controller: chrome,
        child: const MaterialApp(
          home: Scaffold(body: Center(child: DesktopSearchBox())),
        ),
      ),
    );
    await tester.pump();
    final field = find.byType(TextField);
    expect(field, findsOneWidget);
    await tester.enterText(field, 'hello');
    expect(queries.last, 'hello');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    expect(queries.last, 'hello');
    await tester.enterText(field, '');
    expect(queries.last, '');
    expect(
      tester.widget<TextField>(field).decoration!.hintText,
      'Search favorites',
    );
  });

  testWidgets('command center is hidden below the expanded breakpoint', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final chrome = DesktopChromeController();
    addTearDown(chrome.dispose);

    await tester.pumpWidget(
      DesktopChromeScope(
        controller: chrome,
        child: const MaterialApp(
          home: Scaffold(body: Center(child: DesktopSearchBox())),
        ),
      ),
    );

    expect(find.byType(TextField), findsNothing);
  });

  testWidgets(
    'hovering the bookshelf switch no longer triggers the preview while focus '
    'and click keep working',
    (tester) async {
      // The preview claims are process-wide singletons.
      resetBookshelfPreview();
      addTearDown(resetBookshelfPreview);
      var toggles = 0;
      final chrome = DesktopChromeController()
        ..setBookshelf(toggle: () => toggles++, expanded: false);
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        DesktopChromeScope(
          controller: chrome,
          child: const MaterialApp(
            home: Scaffold(body: Center(child: DesktopBookshelfToggle())),
          ),
        ),
      );
      await tester.pump();

      final switchFinder = find.byTooltip('Toggle bookshelf');
      expect(switchFinder, findsOneWidget);

      // A real hover must not claim the preview pointer any more.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(900, 600));
      await tester.pump();
      await mouse.moveTo(tester.getCenter(switchFinder));
      await tester.pump(const Duration(milliseconds: 500));
      expect(bookshelfPreviewPointer.value, isFalse);
      expect(bookshelfPreviewFocus.value, isFalse);

      // Keyboard focus stays the accessible equivalent of the edge hot zone.
      final button = tester.widget<IconButton>(find.byType(IconButton));
      button.focusNode!.requestFocus();
      await tester.pump();
      expect(bookshelfPreviewFocus.value, isTrue);
      expect(bookshelfPreviewPointer.value, isFalse);

      // Clicking still toggles the pinned sidebar.
      await tester.tap(switchFinder);
      await tester.pump();
      expect(toggles, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'workspace nav controls share a 40x36 hit target and 18px icons on one '
    'vertical center',
    (tester) async {
      final chrome = DesktopChromeController()
        ..setBookshelf(toggle: () {}, expanded: true)
        ..setWorkspaceActions(
          DesktopWorkspaceActions(
            newTab: () {},
            closeTab: () {},
            nextTab: () {},
            previousTab: () {},
            back: () {},
            forward: () {},
          ),
        )
        ..setNavigationAvailability(canGoBack: true, canForward: true);
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        DesktopChromeScope(
          controller: chrome,
          child: const MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  height: AppSizes.floatingNavHeight,
                  child: DesktopWorkspaceNavControls(),
                ),
              ),
            ),
          ),
        ),
      );

      final toggle = find.byTooltip('Toggle bookshelf');
      final back = find.byTooltip('Back');
      final forward = find.byTooltip('Go forward');
      final refresh = find.byTooltip('Refresh');
      expect(toggle, findsOneWidget);
      expect(back, findsOneWidget);
      expect(forward, findsOneWidget);
      expect(refresh, findsOneWidget);

      // Every control is one `navControlWidth` × `floatingNavHeight` target
      // (`design-spec.md` §4, §7.1).
      for (final control in [toggle, back, forward, refresh]) {
        expect(
          tester.getSize(control),
          const Size(AppSizes.navControlWidth, AppSizes.floatingNavHeight),
        );
        expect(
          tester.getSize(control),
          const Size(40, 36),
          reason: 'token values are part of the contract',
        );
      }
      expect(AppSizes.navControlWidth, 40);
      expect(AppSizes.floatingNavHeight, 36);

      final toggleCenter = tester.getCenter(toggle).dy;
      expect(tester.getCenter(back).dy, toggleCenter);
      expect(tester.getCenter(forward).dy, toggleCenter);
      expect(tester.getCenter(refresh).dy, toggleCenter);

      // Row order: sidebar switch, back, forward, refresh.
      expect(
        tester.getCenter(back).dx,
        tester.getCenter(toggle).dx + AppSizes.navControlWidth,
      );
      expect(
        tester.getCenter(forward).dx,
        tester.getCenter(back).dx + AppSizes.navControlWidth,
      );
      expect(
        tester.getCenter(refresh).dx,
        tester.getCenter(forward).dx + AppSizes.navControlWidth,
      );

      // One icon size for all four controls.
      expect(
        tester.widget<Icon>(find.byIcon(Icons.view_sidebar_outlined)).size,
        AppSizes.shellIconSize,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.arrow_back)).size,
        AppSizes.shellIconSize,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.arrow_forward)).size,
        AppSizes.shellIconSize,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.refresh)).size,
        AppSizes.shellIconSize,
      );
      expect(AppSizes.shellIconSize, 18);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'nav controls keep disabled back/forward, callbacks and keyboard focus',
    (tester) async {
      var toggles = 0, backs = 0, forwards = 0;
      final chrome = DesktopChromeController()
        ..setBookshelf(toggle: () => toggles++, expanded: true)
        ..bindGlobalActions(
          openSettings: () {},
          openSearch: () {},
          navigate: (_) {},
          back: () => backs++,
        )
        ..setWorkspaceActions(
          DesktopWorkspaceActions(
            newTab: () {},
            closeTab: () {},
            nextTab: () {},
            previousTab: () {},
            back: () {},
            forward: () => forwards++,
          ),
        )
        ..setNavigationAvailability(canGoBack: false, canForward: false);
      addTearDown(chrome.dispose);

      Future<void> pump() => tester.pumpWidget(
        DesktopChromeScope(
          controller: chrome,
          child: const MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  height: AppSizes.floatingNavHeight,
                  child: DesktopWorkspaceNavControls(),
                ),
              ),
            ),
          ),
        ),
      );

      await pump();
      final scheme = Theme.of(
        tester.element(find.byTooltip('Back')),
      ).colorScheme;
      IconButton buttonFor(IconData icon) => tester.widget<IconButton>(
        find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)),
      );

      // Unavailable history keeps its slot and reads as disabled.
      expect(buttonFor(Icons.arrow_back).onPressed, isNull);
      expect(buttonFor(Icons.arrow_forward).onPressed, isNull);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.arrow_back)).color,
        scheme.disabledForeground,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.arrow_forward)).color,
        scheme.disabledForeground,
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.tap(find.byTooltip('Go forward'));
      expect(backs, 0);
      expect(forwards, 0);
      expect(tester.getSize(find.byTooltip('Back')), const Size(40, 36));

      // No page registered a refresh handler, so the fourth control keeps its
      // slot and reads as disabled (`design-spec.md` §4).
      expect(buttonFor(Icons.refresh).onPressed, isNull);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.refresh)).color,
        scheme.disabledForeground,
      );
      expect(tester.getSize(find.byTooltip('Refresh')), const Size(40, 36));
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump();

      // Keyboard focus reaches the sidebar switch and Enter activates it.
      final toggleButton = buttonFor(Icons.view_sidebar_outlined);
      expect(toggleButton.focusNode, isNotNull);
      toggleButton.focusNode!.requestFocus();
      await tester.pump();
      expect(toggleButton.focusNode!.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(toggles, 1);

      // Callbacks fire once history becomes available.
      chrome.setNavigationAvailability(canGoBack: true, canForward: true);
      await pump();
      await tester.tap(find.byTooltip('Back'));
      await tester.tap(find.byTooltip('Go forward'));
      await tester.tap(find.byTooltip('Toggle bookshelf'));
      expect(backs, 1);
      expect(forwards, 1);
      expect(toggles, 2);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'translation.json provides localized Close, Minimize and Zoom labels',
    () {
      final json =
          jsonDecode(File('assets/translation.json').readAsStringSync())
              as Map<String, dynamic>;
      final zhCn = json['zh_CN'] as Map<String, dynamic>;
      final zhTw = json['zh_TW'] as Map<String, dynamic>;
      expect(zhCn['Close'], isNotNull);
      expect(zhCn['Minimize'], '最小化');
      expect(zhCn['Zoom'], '缩放');
      expect(zhTw['Close'], isNotNull);
      expect(zhTw['Minimize'], '最小化');
      expect(zhTw['Zoom'], '縮放');
    },
  );

  testWidgets(
    'macOS sidebar header draws flat 12px traffic dots 12px from the panel '
    'edges on the navigation center line without touching native bridge',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      final nativeCalls = <MethodCall>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(DesktopTrafficLights.channel, (
        call,
      ) async {
        nativeCalls.add(call);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          DesktopTrafficLights.channel,
          null,
        ),
      );
      final chrome = DesktopChromeController()
        ..setBookshelf(toggle: () {}, expanded: true)
        ..setNavigationAvailability(canGoBack: true, canForward: true);
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        DesktopChromeScope(
          controller: chrome,
          child: const MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                // Panel outer rect is inset 8 from the window top-left; the
                // header sits at the panel's own top-left.
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.sm),
                  child: SizedBox(
                    width: AppSizes.bookshelfWidth - 2 * AppSpacing.sm,
                    child: DesktopSidebarHeader(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      // First frame already carries the dots (no async native placement).
      expect(find.byType(DesktopSidebarTrafficLights), findsOneWidget);
      await tester.pumpAndSettle();

      expect(AppSizes.titleBarHeight, 36);
      expect(AppSizes.trafficLightSize, 12);
      expect(AppSizes.trafficLightSpacing, 8);
      expect(AppSizes.trafficLightLeadingInset, 12);
      expect(DesktopSidebarHeader.controlCenterY, 18);
      expect(DesktopSidebarHeader.controlCenterY, AppSizes.titleBarHeight / 2);
      expect(DesktopSidebarHeader.macOSNavControlsLeading, 80);
      expect(
        DesktopSidebarHeader.macOSNavControlsLeading,
        AppSizes.trafficLightLeadingInset +
            DesktopSidebarTrafficLights.width +
            AppSpacing.lg,
      );
      expect(DesktopSidebarTrafficLights.width, 52);
      expect(DesktopSidebarHeader.trafficLightCenters, const [
        Offset(26, 26),
        Offset(46, 26),
        Offset(66, 26),
      ]);
      expect(
        find.descendant(
          of: find.byType(DesktopSidebarTrafficLights),
          matching: find.byType(Tooltip),
        ),
        findsNothing,
      );

      final headerFinder = find.byKey(const ValueKey('desktop-sidebar-header'));
      final headerRect = tester.getRect(headerFinder);
      expect(headerRect.left, AppSpacing.sm);
      expect(headerRect.top, AppSpacing.sm);
      expect(headerRect.height, AppSizes.titleBarHeight);

      final toggle = find.byKey(const ValueKey('sidebar-header-toggle'));
      final back = find.byKey(const ValueKey('sidebar-header-back'));
      final forward = find.byKey(const ValueKey('sidebar-header-forward'));
      final refresh = find.byKey(const ValueKey('sidebar-header-refresh'));
      for (final control in [toggle, back, forward, refresh]) {
        expect(control, findsOneWidget);
        expect(tester.getSize(control), const Size(40, 36));
      }
      expect(
        tester.getRect(toggle).left - headerRect.left,
        DesktopSidebarHeader.macOSNavControlsLeading,
      );
      final center = tester.getCenter(toggle).dy;
      expect(center, 26);
      expect(center, AppSpacing.sm + DesktopSidebarHeader.controlCenterY);
      expect(center - headerRect.top, DesktopSidebarHeader.controlCenterY);
      expect(tester.getCenter(back).dy, center);
      expect(tester.getCenter(forward).dy, center);
      expect(tester.getCenter(refresh).dy, center);

      final groupFinder = find.descendant(
        of: headerFinder,
        matching: find.byType(DesktopSidebarTrafficLights),
      );
      expect(groupFinder, findsOneWidget);
      expect(
        tester.getSize(groupFinder),
        const Size(DesktopSidebarTrafficLights.width, 12),
      );

      final dots = <Rect>[];
      for (final (key, color, label) in <(Key, Color, String)>[
        (
          DesktopSidebarTrafficLights.closeKey,
          const Color(0xFFFF5F57),
          'Close',
        ),
        (
          DesktopSidebarTrafficLights.minimizeKey,
          const Color(0xFFFEBC2E),
          'Minimize',
        ),
        (DesktopSidebarTrafficLights.zoomKey, const Color(0xFF28C840), 'Zoom'),
      ]) {
        final dot = find.byKey(key);
        expect(dot, findsOneWidget);
        final rect = tester.getRect(dot);
        dots.add(rect);
        expect(rect.size, const Size(12, 12));
        // Dot's nearest edge is 12px from the panel's top/leading edge; its
        // window-content center is (26, 26), (46, 26), (66, 26).
        expect(rect.top - headerRect.top, AppSizes.trafficLightLeadingInset);
        expect(rect.center.dy, center);
        final decorated = tester.widget<DecoratedBox>(
          find.descendant(of: dot, matching: find.byType(DecoratedBox)),
        );
        final box = decorated.decoration as BoxDecoration;
        expect(box.color, color);
        expect(box.shape, BoxShape.circle);
        expect(box.gradient, isNull);
        expect(box.border, isNull);
        expect(box.boxShadow, isNull);

        // No Tooltip bubble wraps a dot: native hover menu owns hover UX.
        expect(
          find.descendant(of: dot, matching: find.byType(Tooltip)),
          findsNothing,
        );

        final semantics = tester.widget<Semantics>(
          find.descendant(of: dot, matching: find.byType(Semantics)).first,
        );
        expect(semantics.properties.button, isTrue);
        expect(semantics.properties.label, label);
      }
      expect(DesktopSidebarTrafficLights.closeColor, const Color(0xFFFF5F57));
      expect(
        DesktopSidebarTrafficLights.minimizeColor,
        const Color(0xFFFEBC2E),
      );
      expect(DesktopSidebarTrafficLights.zoomColor, const Color(0xFF28C840));

      expect(dots[0].left - headerRect.left, 12);
      expect(dots[0].center.dx, 26);
      expect(dots[1].center.dx, 46);
      expect(dots[2].center.dx, 66);
      expect(dots[1].left - dots[0].right, AppSizes.trafficLightSpacing);
      expect(dots[2].left - dots[1].right, AppSizes.trafficLightSpacing);
      expect(dots.last.right - headerRect.left, 12 + 52);

      // No native slot: only the trailing blank area drags the window.
      expect(
        find.byKey(
          const ValueKey(
            'sidebar-traffic-lights-'
            'slot',
          ),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: headerFinder,
          matching: find.byType(DragToMoveArea),
        ),
        findsOneWidget,
      );
      expect(nativeCalls, isEmpty);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'macOS traffic light dots keep color on hover without Tooltip bubbles '
    'and trigger close, minimize and zoom',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      final windowCalls = <MethodCall>[];
      var maximized = false;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('window_manager'),
        (call) async {
          windowCalls.add(call);
          if (call.method == 'isMaximized') return maximized;
          return null;
        },
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          const MethodChannel('window_manager'),
          null,
        ),
      );
      final nativeCalls = <MethodCall>[];
      messenger.setMockMethodCallHandler(DesktopTrafficLights.channel, (
        call,
      ) async {
        nativeCalls.add(call);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          DesktopTrafficLights.channel,
          null,
        ),
      );

      var toggles = 0, backs = 0, forwards = 0;
      final chrome = DesktopChromeController()
        ..setBookshelf(toggle: () => toggles++, expanded: true)
        ..setNavigationAvailability(canGoBack: true, canForward: true)
        ..setWorkspaceActions(
          DesktopWorkspaceActions(
            newTab: () {},
            closeTab: () {},
            nextTab: () {},
            previousTab: () {},
            back: () => backs++,
            forward: () => forwards++,
          ),
        );
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        DesktopChromeScope(
          controller: chrome,
          child: const MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.sm),
                  child: SizedBox(
                    width: AppSizes.bookshelfWidth - 2 * AppSpacing.sm,
                    child: DesktopSidebarHeader(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Hover never shows a Tooltip bubble and never changes flat color.
      final closeDot = find.byKey(DesktopSidebarTrafficLights.closeKey);
      final closeBoxFinder = find.descendant(
        of: closeDot,
        matching: find.byType(DecoratedBox),
      );
      final colorBefore =
          (tester.widget<DecoratedBox>(closeBoxFinder.first).decoration
                  as BoxDecoration)
              .color;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(900, 700));
      await tester.pump();
      await mouse.moveTo(tester.getCenter(closeDot));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Close'), findsNothing);
      expect(find.byTooltip('Close'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(DesktopSidebarTrafficLights),
          matching: find.byType(Tooltip),
        ),
        findsNothing,
      );
      final colorDuring =
          (tester.widget<DecoratedBox>(closeBoxFinder.first).decoration
                  as BoxDecoration)
              .color;
      expect(colorDuring, colorBefore);
      expect(colorDuring, const Color(0xFFFF5F57));
      await mouse.moveTo(const Offset(900, 700));
      await tester.pumpAndSettle();

      // Close goes through `windowManager.close()`, the close guard path.
      await tester.tap(closeDot);
      await tester.pumpAndSettle();
      expect(windowCalls.map((call) => call.method), contains('close'));
      expect(
        windowCalls.where((call) => call.method == 'startDragging'),
        isEmpty,
      );
      expect([toggles, backs, forwards], [0, 0, 0]);

      windowCalls.clear();
      await tester.tap(find.byKey(DesktopSidebarTrafficLights.minimizeKey));
      await tester.pumpAndSettle();
      expect(windowCalls.map((call) => call.method), ['minimize']);
      expect([toggles, backs, forwards], [0, 0, 0]);

      // Zoom toggles: a windowed window maximizes first.
      windowCalls.clear();
      await tester.tap(find.byKey(DesktopSidebarTrafficLights.zoomKey));
      await tester.pumpAndSettle();
      expect(windowCalls.map((call) => call.method), [
        'isMaximized',
        'maximize',
      ]);
      expect([toggles, backs, forwards], [0, 0, 0]);

      // A maximized window unmaximizes instead.
      maximized = true;
      windowCalls.clear();
      await tester.tap(find.byKey(DesktopSidebarTrafficLights.zoomKey));
      await tester.pumpAndSettle();
      expect(windowCalls.map((call) => call.method), [
        'isMaximized',
        'unmaximize',
      ]);

      // Dragging from a dot never starts window dragging.
      windowCalls.clear();
      await tester.dragFrom(
        tester.getCenter(find.byKey(DesktopSidebarTrafficLights.zoomKey)),
        const Offset(-40, 0),
      );
      await tester.pumpAndSettle();
      expect(
        windowCalls.where((call) => call.method == 'startDragging'),
        isEmpty,
      );

      // The header never talks to the native traffic light channel at all.
      expect(nativeCalls, isEmpty);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'macOS traffic light dots dim and animate glyphs on native hover and '
    'restore on leave or applyState hide',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      DesktopTrafficLights.hovered.value = false;
      addTearDown(() => DesktopTrafficLights.hovered.value = false);

      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('window_manager'),
        (_) async => false,
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          const MethodChannel('window_manager'),
          null,
        ),
      );
      final chrome = DesktopChromeController()
        ..setBookshelf(toggle: () {}, expanded: true)
        ..setNavigationAvailability(canGoBack: true, canForward: true);
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        DesktopChromeScope(
          controller: chrome,
          child: const MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.sm),
                  child: SizedBox(
                    width: AppSizes.bookshelfWidth - 2 * AppSpacing.sm,
                    child: DesktopSidebarHeader(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final group = find.byType(DesktopSidebarTrafficLights);
      final context = tester.element(group);
      final scrim = Theme.of(context).colorScheme.scrim;
      final iconColor = scrim.withValues(alpha: 0.72);

      Color dotColor(Key key) {
        final box = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byKey(key),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        return (box.decoration as BoxDecoration).color!;
      }

      const keys = [
        DesktopSidebarTrafficLights.closeKey,
        DesktopSidebarTrafficLights.minimizeKey,
        DesktopSidebarTrafficLights.zoomKey,
      ];
      const bases = [
        DesktopSidebarTrafficLights.closeColor,
        DesktopSidebarTrafficLights.minimizeColor,
        DesktopSidebarTrafficLights.zoomColor,
      ];
      final centersBefore = [
        for (final k in keys) tester.getCenter(find.byKey(k)),
      ];

      // Idle: base colors and hidden (opacity 0) glyphs, no Tooltip.
      for (var i = 0; i < 3; i++) {
        expect(dotColor(keys[i]), bases[i]);
      }
      final fades = find.descendant(
        of: group,
        matching: find.byType(AnimatedOpacity),
      );
      expect(fades, findsNWidgets(3));
      for (final element in fades.evaluate()) {
        final fade = element.widget as AnimatedOpacity;
        expect(fade.opacity, 0);
        expect(fade.duration, AppMotion.fast);
        expect(fade.curve, Curves.easeOut);
      }

      // Native -> Dart hover event drives the ValueListenableBuilder.
      DesktopTrafficLights.ensureHoverHandler();
      final completer = Completer<ByteData?>();
      messenger.handlePlatformMessage(
        DesktopTrafficLights.channel.name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('trafficLightsHover', true),
        ),
        completer.complete,
      );
      await completer.future;
      await tester.pump();

      for (final element in fades.evaluate()) {
        final fade = element.widget as AnimatedOpacity;
        expect(fade.opacity, 1);
        expect(fade.duration, AppMotion.fast);
      }
      final scales = find.descendant(
        of: group,
        matching: find.byType(AnimatedScale),
      );
      expect(scales, findsNWidgets(3));
      for (final element in scales.evaluate()) {
        final scale = element.widget as AnimatedScale;
        expect(scale.scale, 1);
        expect(scale.duration, AppMotion.fast);
        expect(scale.curve, Curves.easeOut);
      }

      final containers = tester
          .widgetList<AnimatedContainer>(
            find.descendant(
              of: group,
              matching: find.byType(AnimatedContainer),
            ),
          )
          .toList();
      expect(containers.length, 3);
      for (final container in containers) {
        expect(container.duration, AppMotion.fast);
        expect(container.curve, Curves.easeOut);
      }

      // Mid-animation: fill color is between base and dark, fade 0..1.
      await tester.pump(AppMotion.fast ~/ 2);
      final darks = [for (final b in bases) Color.lerp(b, scrim, 0.18)!];
      for (var i = 0; i < 3; i++) {
        final mid = dotColor(keys[i]);
        expect(
          mid,
          isNot(bases[i]),
          reason: 'mid color $i must not equal base',
        );
        expect(
          mid,
          isNot(darks[i]),
          reason: 'mid color $i must not equal dark',
        );
        // Color channels stay between base and target dark channels.
        expect(
          (mid.r - bases[i].r).abs(),
          lessThanOrEqualTo((darks[i].r - bases[i].r).abs() + 1e-6),
        );
        expect(
          (mid.g - bases[i].g).abs(),
          lessThanOrEqualTo((darks[i].g - bases[i].g).abs() + 1e-6),
        );
      }
      final opacityWidgets = tester
          .widgetList<FadeTransition>(
            find.descendant(of: group, matching: find.byType(FadeTransition)),
          )
          .map((w) => w.opacity.value)
          .toList();
      expect(opacityWidgets.length, 3);
      for (final opacity in opacityWidgets) {
        expect(opacity, greaterThan(0));
        expect(opacity, lessThan(1));
      }

      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        expect(dotColor(keys[i]), darks[i]);
      }
      for (final (iconData, size) in const [
        (Icons.close, 8.0),
        (Icons.remove, 8.0),
        (Icons.open_in_full, 7.0),
      ]) {
        final icons = find.descendant(
          of: group,
          matching: find.byIcon(iconData),
        );
        expect(icons, findsOneWidget);
        final icon = tester.widget<Icon>(icons);
        expect(icon.size, size);
        expect(icon.color, iconColor);
      }
      // Geometry, Semantics and no-Tooltip contract unchanged.
      for (var i = 0; i < 3; i++) {
        expect(tester.getSize(find.byKey(keys[i])), const Size(12, 12));
        expect(tester.getCenter(find.byKey(keys[i])), centersBefore[i]);
        expect(
          tester
              .widget<Semantics>(
                find
                    .descendant(
                      of: find.byKey(keys[i]),
                      matching: find.byType(Semantics),
                    )
                    .first,
              )
              .properties
              .button,
          isTrue,
        );
      }
      expect(
        find.descendant(of: group, matching: find.byType(Tooltip)),
        findsNothing,
      );

      // Leaving hover animates colors back to base and fades glyphs out.
      DesktopTrafficLights.hovered.value = false;
      await tester.pump();
      await tester.pump(AppMotion.fast ~/ 2);
      for (var i = 0; i < 3; i++) {
        final midLeave = dotColor(keys[i]);
        expect(midLeave, isNot(darks[i]));
        expect(midLeave, isNot(bases[i]));
      }
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        expect(dotColor(keys[i]), bases[i]);
      }
      for (final element in fades.evaluate()) {
        expect((element.widget as AnimatedOpacity).opacity, 0);
      }

      // Hiding / clearing via applyState resets hovered and un-dims dots.
      DesktopTrafficLights.hovered.value = true;
      await tester.pumpAndSettle();
      expect(
        dotColor(DesktopSidebarTrafficLights.closeKey),
        isNot(bases.first),
      );
      DesktopTrafficLights(setNativeState: (payload) async {}).applyState(
        visible: false,
        centers: DesktopSidebarHeader.trafficLightCenters,
      );
      expect(DesktopTrafficLights.hovered.value, isFalse);
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        expect(dotColor(keys[i]), bases[i]);
      }
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'macOS sidebar header same-frame hand-over mounts dots immediately with '
    'zero native traffic-light channel calls',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.macOS);
      final nativeCalls = <MethodCall>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(DesktopTrafficLights.channel, (
        call,
      ) async {
        nativeCalls.add(call);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          DesktopTrafficLights.channel,
          null,
        ),
      );
      final chrome = DesktopChromeController()
        ..setBookshelf(toggle: () {}, expanded: true)
        ..setNavigationAvailability(canGoBack: true, canForward: true);
      addTearDown(chrome.dispose);

      Widget harness(Key headerKey) => DesktopChromeScope(
        controller: chrome,
        child: MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: SizedBox(
                  width: AppSizes.bookshelfWidth - 2 * AppSpacing.sm,
                  child: DesktopSidebarHeader(key: headerKey),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(harness(const ValueKey('pinned-sidebar')));
      expect(find.byKey(DesktopSidebarTrafficLights.closeKey), findsOneWidget);
      expect(
        tester.getRect(find.byKey(DesktopSidebarTrafficLights.closeKey)).top,
        20,
      );

      await tester.pumpWidget(harness(const ValueKey('hover-preview')));
      expect(find.byType(DesktopSidebarHeader), findsOneWidget);
      expect(find.byKey(DesktopSidebarTrafficLights.closeKey), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
      expect(nativeCalls, isEmpty);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'Linux sidebar header draws no traffic lights, no slot and never calls '
    'native code',
    (tester) async {
      expect(debugDefaultTargetPlatformOverride, TargetPlatform.linux);
      final nativeCalls = <MethodCall>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(DesktopTrafficLights.channel, (
        call,
      ) async {
        nativeCalls.add(call);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          DesktopTrafficLights.channel,
          null,
        ),
      );
      final chrome = DesktopChromeController()
        ..setBookshelf(toggle: () {}, expanded: true)
        ..setNavigationAvailability(canGoBack: true, canForward: true);
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        DesktopChromeScope(
          controller: chrome,
          child: const MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: AppSizes.bookshelfWidth,
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.sm),
                    child: DesktopSidebarHeader(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
      expect(
        find.byKey(
          const ValueKey(
            'sidebar-traffic-lights-'
            'slot',
          ),
        ),
        findsNothing,
      );
      for (final label in const ['Close', 'Minimize', 'Zoom']) {
        expect(find.byTooltip(label), findsNothing);
      }
      final headerRect = tester.getRect(
        find.byKey(const ValueKey('desktop-sidebar-header')),
      );
      expect(headerRect.top, AppSpacing.sm);
      expect(
        tester
                .getRect(find.byKey(const ValueKey('sidebar-header-toggle')))
                .left -
            headerRect.left,
        AppSpacing.sm,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('desktop-sidebar-header')),
          matching: find.byType(DragToMoveArea),
        ),
        findsOneWidget,
      );
      expect(nativeCalls, isEmpty);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(nativeCalls, isEmpty);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );
}
