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

  testWidgets(
    'macOS sidebar header reserves the native traffic light slot and asks '
    'AppKit for the (26, 26) center',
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

      // `design-spec.md` §4, §7.1: 8px panel inset + 12px gap + 6px button
      // radius puts the native close button's center at (26, 26) in window
      // content coordinates; AppKit shifts the other two with it and keeps
      // the system's current native relative spacing (23pt on macOS 27).
      expect(AppSizes.titleBarHeight, 36);
      expect(AppSizes.macTrafficLightsWidth, 68);
      expect(AppSizes.trafficLightSize, 12);
      expect(AppSizes.trafficLightLeadingInset, 12);
      expect(DesktopSidebarHeader.controlCenterY, 18);
      expect(DesktopSidebarHeader.controlCenterY, AppSizes.titleBarHeight / 2);
      expect(DesktopSidebarHeader.nativeTrafficLightsInset, 20);
      expect(
        DesktopSidebarHeader.nativeTrafficLightsCenter,
        const Offset(26, 26),
      );
      expect(DesktopSidebarHeader.macOSNavControlsLeading, 80);
      expect(
        DesktopSidebarHeader.macOSNavControlsLeading,
        AppSizes.macTrafficLightsWidth + AppSpacing.md,
      );

      final headerFinder = find.byKey(const ValueKey('desktop-sidebar-header'));
      final headerRect = tester.getRect(headerFinder);
      expect(headerRect.top, AppSpacing.sm);
      expect(headerRect.height, AppSizes.titleBarHeight);

      // No self-drawn dots and no fake window buttons: the native standard
      // buttons keep their system look and the zoom hover menu.
      for (final label in const ['Close', 'Minimize', 'Zoom']) {
        expect(find.byTooltip(label), findsNothing);
      }
      for (final key in const [
        ValueKey('sidebar-traffic-light-close'),
        ValueKey('sidebar-traffic-light-minimize'),
        ValueKey('sidebar-traffic-light-zoom'),
      ]) {
        expect(find.byKey(key), findsNothing);
      }

      // The leading slot reserves the native button width and keeps dragging
      // the window; one `AppSpacing.md` gap puts the navigation controls at 80
      // inside the panel.
      final slot = find.byKey(const ValueKey('sidebar-traffic-lights-slot'));
      expect(slot, findsOneWidget);
      expect(tester.widget(slot), isA<DragToMoveArea>());
      final slotRect = tester.getRect(slot);
      expect(slotRect.left, headerRect.left);
      expect(slotRect.width, AppSizes.macTrafficLightsWidth);
      expect(slotRect.width, 68);
      expect(slotRect.height, AppSizes.titleBarHeight);
      final toggle = find.byKey(const ValueKey('sidebar-header-toggle'));
      final back = find.byKey(const ValueKey('sidebar-header-back'));
      final forward = find.byKey(const ValueKey('sidebar-header-forward'));
      final refresh = find.byKey(const ValueKey('sidebar-header-refresh'));
      expect(
        tester.getRect(toggle).left - headerRect.left,
        DesktopSidebarHeader.macOSNavControlsLeading,
      );
      expect(tester.getRect(toggle).left - slotRect.right, AppSpacing.md);
      for (final control in [toggle, back, forward, refresh]) {
        expect(control, findsOneWidget);
        expect(tester.getSize(control), const Size(40, 36));
      }
      final center = tester.getCenter(toggle).dy;
      expect(center, AppSpacing.sm + DesktopSidebarHeader.controlCenterY);
      expect(center, 26);
      expect(center - headerRect.top, DesktopSidebarHeader.controlCenterY);
      expect(tester.getCenter(back).dy, center);
      expect(tester.getCenter(forward).dy, center);
      expect(tester.getCenter(refresh).dy, center);
      expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byTooltip('Go forward'), findsOneWidget);
      expect(find.byTooltip('Refresh'), findsOneWidget);
      // The slot plus the trailing blank area — nothing else drags the window.
      expect(
        find.descendant(
          of: headerFinder,
          matching: find.byType(DragToMoveArea),
        ),
        findsNWidgets(2),
      );

      // Mounting the header asks for the center and nothing else: visibility
      // stays with the workspace.
      expect(DesktopTrafficLights.centerMethod, 'setTrafficLightsCenter');
      expect(nativeCalls.map((call) => call.method), [
        DesktopTrafficLights.centerMethod,
      ]);
      expect(nativeCalls.single.arguments, {'x': 26.0, 'y': 26.0});

      // Unmounting the header hands AppKit its own placement back.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(nativeCalls.map((call) => call.method), [
        DesktopTrafficLights.centerMethod,
        DesktopTrafficLights.centerMethod,
      ]);
      expect(nativeCalls.last.arguments, isNull);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'macOS sidebar header keeps the aligned center across a same-frame '
    'hand-over',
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
              child: SizedBox(
                width: AppSizes.bookshelfWidth,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: DesktopSidebarHeader(key: headerKey),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(harness(const ValueKey('pinned-sidebar')));
      await tester.pumpAndSettle();
      expect(nativeCalls.single.arguments, {'x': 26.0, 'y': 26.0});

      // The pinned sidebar and the hover preview never stay mounted together,
      // but the replacement header mounts during the build phase while the old
      // one is only disposed at the end of the frame: that dispose must not
      // clear the center the new header still needs.
      await tester.pumpWidget(harness(const ValueKey('hover-preview')));
      await tester.pumpAndSettle();
      expect(nativeCalls.where((call) => call.arguments == null), isEmpty);
      expect(nativeCalls.last.arguments, {'x': 26.0, 'y': 26.0});

      // With no header left the native buttons go back to AppKit's placement.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(nativeCalls.last.arguments, isNull);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'Linux sidebar header reserves no traffic light slot and never calls '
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

      // Linux keeps its own window buttons: no slot, no self-drawn dots and no
      // alignment request.
      expect(
        find.byKey(const ValueKey('sidebar-traffic-lights-slot')),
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
      expect(nativeCalls, isEmpty);

      // Unmounting leaves the channel untouched as well.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(nativeCalls, isEmpty);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );
}
