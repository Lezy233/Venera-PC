import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/app_shell/desktop_menus.dart';
import 'package:venera_next/app_shell/global_shortcuts.dart';
import 'package:venera_next/components/bookshelf_workspace.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/window_frame.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/shortcuts/shortcut_registry.dart';

/// Counts prove which navigation action each surface actually invoked.
class _Counters {
  int back = 0;
  int forward = 0;
}

DesktopWorkspaceActions _workspaceActions(_Counters counters) =>
    DesktopWorkspaceActions(
      newTab: () {},
      closeTab: () {},
      nextTab: () {},
      previousTab: () {},
      back: () => counters.back++,
      forward: () => counters.forward++,
    );

void mockWindowManager(WidgetTester tester) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('window_manager'),
    (call) async => false,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      null,
    ),
  );
}

Future<void> pumpTitleBar(
  WidgetTester tester,
  DesktopChromeController chrome,
) async {
  await tester.pumpWidget(
    DesktopChromeScope(
      controller: chrome,
      child: const MaterialApp(
        home: WindowFrame(Scaffold(body: SizedBox.expand())),
      ),
    ),
  );
  await tester.pump();
}

Future<void> pumpBookshelfToolbar(
  WidgetTester tester,
  DesktopChromeController chrome,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: DesktopChromeScope(
        controller: chrome,
        child: const Scaffold(
          body: BookshelfWorkspace(
            navigation: SizedBox(),
            child: SizedBox.expand(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

IconButton iconButton(WidgetTester tester, IconData icon) =>
    tester.widget<IconButton>(find.widgetWithIcon(IconButton, icon));

List<PlatformMenuItem> menuItems(DesktopChromeController chrome) =>
    DesktopApplicationMenuBar.menus(
      chrome,
      macOS: false,
    ).expand((menu) => menu.menus).toList();

PlatformMenuItem menuItem(DesktopChromeController chrome, String label) =>
    menuItems(chrome).singleWhere((item) => item.label == label);

Future<void> altArrow(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
  await tester.pump();
}

void main() {
  setUpAll(() {
    App.dataPath = Directory.systemTemp.path;
    App.cachePath = Directory.systemTemp.path;
  });

  tearDown(() => shortcutCaptureOwner.value = null);

  testWidgets(
    '3.4 title bar Back and Forward stay mounted and disable at each history boundary',
    (tester) async {
      mockWindowManager(tester);
      final counters = _Counters();
      final chrome = DesktopChromeController();
      addTearDown(chrome.dispose);
      chrome.bindGlobalActions(
        openSettings: () {},
        openSearch: () {},
        navigate: (_) {},
        back: () => counters.back++,
      );
      chrome.setWorkspaceActions(_workspaceActions(counters));
      chrome.setNavigationAvailability(canGoBack: false, canForward: false);

      await pumpTitleBar(tester, chrome);

      // Disabled controls keep occupying their slots instead of shrinking.
      expect(
        find.widgetWithIcon(IconButton, Icons.arrow_back),
        findsOneWidget,
      );
      expect(
        find.widgetWithIcon(IconButton, Icons.arrow_forward),
        findsOneWidget,
      );
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byTooltip('Go forward'), findsOneWidget);
      expect(iconButton(tester, Icons.arrow_back).onPressed, isNull);
      expect(iconButton(tester, Icons.arrow_forward).onPressed, isNull);

      final scheme = Theme.of(
        tester.element(find.byType(WindowFrame)),
      ).colorScheme;
      expect(
        tester.widget<Icon>(find.byIcon(Icons.arrow_back)).color,
        scheme.disabledForeground,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.arrow_forward)).color,
        scheme.disabledForeground,
      );

      // One pushed page: Back is usable, Forward is not.
      chrome.setNavigationAvailability(canGoBack: true, canForward: false);
      await tester.pump();
      expect(iconButton(tester, Icons.arrow_back).onPressed, isNotNull);
      expect(iconButton(tester, Icons.arrow_forward).onPressed, isNull);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.arrow_forward)).color,
        scheme.disabledForeground,
      );

      // Going back once returns to the stack bottom and enables Forward.
      await tester.tap(find.widgetWithIcon(IconButton, Icons.arrow_back));
      await tester.pump();
      expect(counters.back, 1);
      chrome.setNavigationAvailability(canGoBack: false, canForward: true);
      await tester.pump();
      expect(iconButton(tester, Icons.arrow_back).onPressed, isNull);
      expect(iconButton(tester, Icons.arrow_forward).onPressed, isNotNull);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.arrow_forward)).color,
        isNull,
        reason: 'An enabled Forward icon uses the default foreground',
      );

      await tester.tap(find.widgetWithIcon(IconButton, Icons.arrow_forward));
      await tester.pump();
      expect(counters.forward, 1);
    },
  );

  testWidgets(
    '3.4 Navigate menu mirrors title bar availability and invokes the same actions',
    (tester) async {
      final counters = _Counters();
      final chrome = DesktopChromeController();
      addTearDown(chrome.dispose);
      chrome.bindGlobalActions(
        openSettings: () {},
        openSearch: () {},
        navigate: (_) {},
        back: () => counters.back++,
      );
      chrome.setWorkspaceActions(_workspaceActions(counters));
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));

      // Stack bottom without forward history: both entries remain listed but
      // disabled, matching the title bar slots.
      chrome.setNavigationAvailability(canGoBack: false, canForward: false);
      expect(menuItems(chrome).where((i) => i.label == 'Back'), hasLength(1));
      expect(
        menuItems(chrome).where((i) => i.label == 'Go forward'),
        hasLength(1),
      );
      expect(menuItem(chrome, 'Back').onSelected, isNull);
      expect(menuItem(chrome, 'Go forward').onSelected, isNull);
      expect(
        ShortcutCodec.encode(
          menuItem(chrome, 'Go forward').shortcut as SingleActivator,
        ),
        'alt+arrowright',
        reason: 'The accelerator stays displayed while the action is disabled',
      );

      // One pushed page: Back matches the enabled title bar button.
      chrome.setNavigationAvailability(canGoBack: true, canForward: false);
      expect(menuItem(chrome, 'Back').onSelected, isNotNull);
      expect(menuItem(chrome, 'Go forward').onSelected, isNull);
      menuItem(chrome, 'Back').onSelected!();
      expect(counters.back, 1);

      // After one back: Forward matches the enabled title bar button.
      chrome.setNavigationAvailability(canGoBack: false, canForward: true);
      expect(menuItem(chrome, 'Back').onSelected, isNull);
      expect(menuItem(chrome, 'Go forward').onSelected, isNotNull);
      menuItem(chrome, 'Go forward').onSelected!();
      expect(counters.forward, 1);
    },
  );

  testWidgets(
    '3.4 bookshelf toolbar Back and Forward share the navigation availability',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final counters = _Counters();
      final chrome = DesktopChromeController();
      addTearDown(chrome.dispose);
      chrome.bindGlobalActions(
        openSettings: () {},
        openSearch: () {},
        navigate: (_) {},
        back: () => counters.back++,
      );
      chrome.setWorkspaceActions(_workspaceActions(counters));

      chrome.setNavigationAvailability(canGoBack: false, canForward: true);
      await pumpBookshelfToolbar(tester, chrome);

      expect(
        find.widgetWithIcon(IconButton, Icons.arrow_back),
        findsOneWidget,
      );
      expect(
        find.widgetWithIcon(IconButton, Icons.arrow_forward),
        findsOneWidget,
      );
      expect(iconButton(tester, Icons.arrow_back).onPressed, isNull);
      expect(iconButton(tester, Icons.arrow_forward).onPressed, isNotNull);

      chrome.setNavigationAvailability(canGoBack: true, canForward: false);
      await tester.pumpAndSettle();
      expect(iconButton(tester, Icons.arrow_back).onPressed, isNotNull);
      expect(iconButton(tester, Icons.arrow_forward).onPressed, isNull);

      final scheme = Theme.of(
        tester.element(find.byType(BookshelfWorkspace)),
      ).colorScheme;
      expect(
        tester.widget<Icon>(find.byIcon(Icons.arrow_forward)).color,
        scheme.disabledForeground,
      );
    },
  );

  testWidgets(
    '3.5 Alt+Right forwards and Alt+Left backs; typing and capture suppress both',
    (tester) async {
      final counters = _Counters();
      final chrome = DesktopChromeController();
      final body = FocusNode();
      addTearDown(chrome.dispose);
      addTearDown(body.dispose);
      chrome.setWorkspaceActions(_workspaceActions(counters));

      await tester.pumpWidget(
        MaterialApp(
          home: GlobalShortcuts(
            chrome: chrome,
            child: Focus(
              focusNode: body,
              autofocus: true,
              child: const Scaffold(
                body: Center(child: TextField()),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await altArrow(tester, LogicalKeyboardKey.arrowRight);
      expect(counters.forward, 1);
      expect(counters.back, 0);

      await altArrow(tester, LogicalKeyboardKey.arrowLeft);
      expect(counters.back, 1);
      expect(counters.forward, 1);

      // Typing: both navigation chords must fall through to the text field.
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(
        shortcutTextInputFocused(),
        isTrue,
        reason: 'The text guard must be the active suppression path',
      );
      await altArrow(tester, LogicalKeyboardKey.arrowRight);
      await altArrow(tester, LogicalKeyboardKey.arrowLeft);
      expect(counters.forward, 1);
      expect(counters.back, 1);

      // Shortcut capture (settings recorder) suspends both chords.
      body.requestFocus();
      await tester.pump();
      shortcutCaptureOwner.value = Object();
      await altArrow(tester, LogicalKeyboardKey.arrowRight);
      await altArrow(tester, LogicalKeyboardKey.arrowLeft);
      expect(counters.forward, 1);
      expect(counters.back, 1);

      // Releasing capture restores dispatch for navigation with counts intact.
      shortcutCaptureOwner.value = null;
      await tester.pump();
      await altArrow(tester, LogicalKeyboardKey.arrowRight);
      expect(counters.forward, 2);
      expect(counters.back, 1);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('3.5 workspace.forward resolves to Alt+Right on every platform', (
    tester,
  ) async {
    for (final macOS in [false, true]) {
      expect(
        AppShortcutRegistry.resolve(
          null,
          macOS: macOS,
        )['workspace.forward']!.map(ShortcutCodec.encode),
        ['alt+arrowright'],
      );
      expect(
        AppShortcutRegistry.resolve(
          null,
          macOS: macOS,
        )['workspace.back']!.map(ShortcutCodec.encode),
        ['alt+arrowleft'],
      );
    }
  });
}
