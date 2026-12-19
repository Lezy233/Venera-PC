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
      expect(toggle, findsOneWidget);
      expect(back, findsOneWidget);
      expect(forward, findsOneWidget);

      // Every control is one `navControlWidth` × `floatingNavHeight` target
      // (`design-spec.md` §4, §7.1).
      for (final control in [toggle, back, forward]) {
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

      // One icon size for all three controls.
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

  testWidgets(
    'macOS sidebar header draws three flat traffic dots 12px from the panel '
    'edges on the navigation center line',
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
                // The sidebar panel keeps its `AppSpacing.sm` inset on every
                // side in the side tab bar form.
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

      // `design-spec.md` §4, §7.1: the panel inset is 8 on every side, so the
      // 36-high header starts 8px in and its controls center at 8 + 18 = 26.
      expect(AppSizes.titleBarHeight, 36);
      expect(AppSizes.trafficLightSize, 12);
      expect(AppSizes.trafficLightSpacing, 8);
      expect(AppSizes.trafficLightLeadingInset, 12);
      expect(DesktopSidebarHeader.controlCenterY, 18);
      expect(DesktopSidebarHeader.controlCenterY, AppSizes.titleBarHeight / 2);
      expect(DesktopSidebarHeader.macOSNavControlsLeading, 80);
      expect(DesktopSidebarTrafficLights.width, 52);
      final headerFinder = find.byKey(const ValueKey('desktop-sidebar-header'));
      final headerRect = tester.getRect(headerFinder);
      expect(headerRect.top, AppSpacing.sm);
      expect(headerRect.height, AppSizes.titleBarHeight);
      expect(nativeCalls, isEmpty);

      final toggle = find.byKey(const ValueKey('sidebar-header-toggle'));
      final back = find.byKey(const ValueKey('sidebar-header-back'));
      final forward = find.byKey(const ValueKey('sidebar-header-forward'));
      for (final control in [toggle, back, forward]) {
        expect(control, findsOneWidget);
        expect(tester.getSize(control), const Size(40, 36));
      }
      final center = tester.getCenter(toggle).dy;
      expect(center, AppSpacing.sm + DesktopSidebarHeader.controlCenterY);
      expect(center, 26);
      expect(center - headerRect.top, DesktopSidebarHeader.controlCenterY);
      expect(tester.getCenter(back).dy, center);
      expect(tester.getCenter(forward).dy, center);
      expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byTooltip('Go forward'), findsOneWidget);

      // The self-drawn dots keep the navigation controls at their old 80px
      // leading offset inside the header row.
      expect(
        tester.getRect(toggle).left - headerRect.left,
        DesktopSidebarHeader.macOSNavControlsLeading,
      );
      expect(
        find.descendant(
          of: headerFinder,
          matching: find.byType(DesktopSidebarTrafficLights),
        ),
        findsOneWidget,
      );
      final dots = <Rect>[];
      for (final (key, color, label) in <(Key, Color, String)>[
        (
          DesktopSidebarTrafficLights.closeKey,
          DesktopSidebarTrafficLights.closeColor,
          'Close',
        ),
        (
          DesktopSidebarTrafficLights.minimizeKey,
          DesktopSidebarTrafficLights.minimizeColor,
          'Minimize',
        ),
        (
          DesktopSidebarTrafficLights.zoomKey,
          DesktopSidebarTrafficLights.zoomColor,
          'Zoom',
        ),
      ]) {
        final dot = find.byKey(key);
        expect(dot, findsOneWidget);
        final rect = tester.getRect(dot);
        dots.add(rect);
        expect(rect.size, const Size(12, 12));
        expect(rect.top - headerRect.top, AppSizes.trafficLightLeadingInset);
        expect(rect.center.dy, center);
        final decoration =
            tester
                    .widget<DecoratedBox>(
                      find.descendant(
                        of: dot,
                        matching: find.byType(DecoratedBox),
                      ),
                    )
                    .decoration
                as BoxDecoration;
        expect(decoration.color, color);
        expect(decoration.shape, BoxShape.circle);
        expect(decoration.gradient, isNull);
        expect(decoration.border, isNull);
        expect(decoration.boxShadow, isNull);
        expect(
          find.descendant(of: dot, matching: find.byTooltip(label)),
          findsOneWidget,
        );
      }
      expect(DesktopSidebarTrafficLights.closeColor, const Color(0xFFFF5F57));
      expect(
        DesktopSidebarTrafficLights.minimizeColor,
        const Color(0xFFFEBC2E),
      );
      expect(DesktopSidebarTrafficLights.zoomColor, const Color(0xFF28C840));
      // Equal top and leading distance from the panel edge.
      expect(
        dots.first.left - headerRect.left,
        AppSizes.trafficLightLeadingInset,
      );
      expect(
        dots.first.top - headerRect.top,
        AppSizes.trafficLightLeadingInset,
      );
      expect(dots[1].left - dots[0].right, AppSizes.trafficLightSpacing);
      expect(dots[2].left - dots[1].right, AppSizes.trafficLightSpacing);
      expect(dots.last.right - headerRect.left, 12 + 52);

      // The header leaves without touching the native buttons either: the
      // visibility bridge belongs to the workspace, not to this header.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(nativeCalls, isEmpty);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'macOS sidebar traffic light dots trigger close, minimize and zoom',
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

      // Close goes through `windowManager.close()`, the same close guard the
      // Quit menu takes (`design-spec.md` §4).
      await tester.tap(find.byKey(DesktopSidebarTrafficLights.closeKey));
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

      // Dragging on a dot never reaches the window-drag region.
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
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets('Linux sidebar header draws no self-drawn traffic lights', (
    tester,
  ) async {
    expect(debugDefaultTargetPlatformOverride, TargetPlatform.linux);
    final windowCalls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('window_manager'), (
      call,
    ) async {
      windowCalls.add(call);
      return null;
    });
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
    for (final label in const ['Close', 'Minimize', 'Zoom']) {
      expect(find.byTooltip(label), findsNothing);
    }
    final headerRect = tester.getRect(
      find.byKey(const ValueKey('desktop-sidebar-header')),
    );
    expect(headerRect.top, AppSpacing.sm);
    expect(
      tester.getRect(find.byKey(const ValueKey('sidebar-header-toggle'))).left -
          headerRect.left,
      AppSpacing.sm,
    );
    expect(windowCalls, isEmpty);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
