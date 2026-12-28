import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/gesture.dart';
import 'package:venera_next/components/window_frame.dart';
import 'package:venera_next/app_shell/global_shortcuts.dart';
import 'package:venera_next/app_shell/desktop_menus.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/settings/keyboard_shortcuts.dart';
import 'package:venera_next/features/settings/settings_page.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/shortcuts/shortcut_registry.dart';
import 'package:venera_next/foundation/shortcuts/shortcut_store.dart';

Future<void> chord(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool alt = false,
  bool shift = false,
}) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (alt) await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  if (alt) await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

Future<T> flush<T>(WidgetTester tester, Future<T> future) async {
  bool done = false;
  T? result;
  Object? error;
  future.then(
    (value) {
      result = value;
      done = true;
    },
    onError: (Object e) {
      error = e;
      done = true;
    },
  );
  for (var i = 0; i < 500 && !done; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(done, true);
  expect(error, isNull);
  return result as T;
}

void main() {
  setUpAll(() => App.dataPath = Directory.systemTemp.path);
  late Directory root;
  late Map<String, dynamic> previous;
  late String path;
  setUp(() {
    root = Directory.systemTemp.createTempSync('shortcuts-test-');
    path = App.dataPath;
    previous =
        jsonDecode(jsonEncode(appdata.toJson()['settings']))
            as Map<String, dynamic>;
    App.dataPath = root.path;
    appdata.settings['shortcutOverrides'] = <String, String>{};
    appdata.settings['language'] = 'en-US';
    appdata.settings['disableSyncFields'] = '';
  });
  tearDown(() {
    previous.forEach((k, v) => appdata.settings[k] = v);
    appdata.settings['shortcutOverrides'] = previous['shortcutOverrides'];
    App.dataPath = path;
    root.deleteSync(recursive: true);
    shortcutCaptureOwner.value = null;
  });

  for (final width in [600.0, 1000.0]) {
    testWidgets('shortcut category follows settings navigation at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: const SettingsPage(initialPage: 6),
        ),
      );
      await tester.pumpAndSettle();
      if (width < 720) {
        expect(find.byType(KeyboardShortcutsSettings), findsNothing);
        await tester.tap(find.text('Keyboard shortcuts'));
        await tester.pumpAndSettle();
        expect(navigator.currentState!.canPop(), true);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(KeyboardShortcutsSettings), findsNothing);
      } else {
        expect(find.byType(KeyboardShortcutsSettings), findsOneWidget);
        expect(
          tester.getTopLeft(find.byType(KeyboardShortcutsSettings)).dx,
          greaterThanOrEqualTo(280),
        );
        expect(navigator.currentState!.canPop(), false);
      }
      expect(find.text('Keyboard shortcuts'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('keycap chips are superellipse surfaces, not rounded boxes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(home: const SettingsPage(initialPage: 6)),
    );
    await tester.pumpAndSettle();

    final keycap = find.byWidgetPredicate((widget) {
      final key = widget.key;
      return key is ValueKey<String> &&
          key.value.startsWith('shortcut-binding-');
    });
    expect(keycap, findsWidgets);

    final surface = tester
        .widget<DecoratedBox>(
          find
              .descendant(of: keycap.first, matching: find.byType(DecoratedBox))
              .first,
        )
        .decoration;
    expect(surface, isA<ShapeDecoration>());
    final shape = (surface as ShapeDecoration).shape;
    expect(shape, isA<RoundedSuperellipseBorder>());
    expect(
      (shape as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(AppRadius.pill),
    );

    final inkWell = tester.widget<ClickInkWell>(
      find
          .descendant(of: keycap.first, matching: find.byType(ClickInkWell))
          .first,
    );
    expect(inkWell.customBorder, isA<RoundedSuperellipseBorder>());
    expect(inkWell.borderRadius, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'global defaults dispatch with the platform right-sidebar exception',
    (tester) async {
      final chrome = DesktopChromeController();
      final body = FocusNode();
      var settings = 0, left = 0, right = 0;
      final tabs = <int>[];
      chrome.bindGlobalActions(
        openSettings: () => settings++,
        openSearch: () {},
        navigate: tabs.add,
        back: () {},
      );
      chrome.setLeftSidebar(
        available: true,
        expanded: true,
        toggle: () => left++,
      );
      chrome.setRightSidebar(
        available: true,
        expanded: true,
        toggle: () => right++,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GlobalShortcuts(
            chrome: chrome,
            child: Focus(
              focusNode: body,
              autofocus: true,
              child: Scaffold(
                body: TextField(focusNode: chrome.searchFocusNode),
              ),
            ),
          ),
        ),
      );
      await chord(tester, LogicalKeyboardKey.comma);
      expect(settings, 1);
      await chord(tester, LogicalKeyboardKey.keyF);
      expect(chrome.searchFocusNode.hasFocus, true);
      body.requestFocus();
      await tester.pump();
      await chord(tester, LogicalKeyboardKey.keyB);
      await chord(tester, LogicalKeyboardKey.keyB, alt: true);
      expect(right, 0, reason: 'Ctrl+Alt+B is no longer the win/linux default');
      await chord(tester, LogicalKeyboardKey.keyB, shift: true);
      expect([left, right], [1, 1]);
      for (final key in [
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
        LogicalKeyboardKey.digit4,
      ]) {
        await chord(tester, key);
      }
      expect(tabs, [0, 1, 2, 3]);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      for (final key in [
        LogicalKeyboardKey.keyB,
        LogicalKeyboardKey.comma,
        LogicalKeyboardKey.digit1,
      ]) {
        await chord(tester, key);
      }
      expect([left, right, settings], [1, 1, 1]);
      expect(tabs, [0, 1, 2, 3]);
      await tester.pumpWidget(const SizedBox());
      body.dispose();
      chrome.dispose();
    },
  );

  testWidgets(
    'override save reload clear and resets round trip without changing other settings',
    (tester) async {
      const store = ShortcutStore();
      await flush(
        tester,
        store.assign(
          'app.openSettings',
          const SingleActivator(
            LogicalKeyboardKey.keyP,
            control: true,
            shift: true,
          ),
        ),
      );
      final file = File('${root.path}/appdata.json');
      final saved = jsonDecode(file.readAsStringSync()) as Map;
      expect(saved['settings']['shortcutOverrides']['app.openSettings'], [
        'ctrl+shift+p',
      ]);
      appdata.settings['shortcutOverrides'] = <String, String>{};
      await flush(tester, appdata.loadDataForTesting(root.path));
      expect(
        ShortcutCodec.encode(store.effective['app.openSettings']!.single),
        'ctrl+shift+p',
      );
      expect(
        await flush(
          tester,
          store.assign(
            'app.openSettings',
            const SingleActivator(LogicalKeyboardKey.keyB, control: true),
          ),
        ),
        isNotNull,
      );
      expect(
        ShortcutCodec.encode(store.effective['app.openSettings']!.single),
        'ctrl+shift+p',
      );
      expect(
        await flush(
          tester,
          store.assign(
            'reader.moveLeft',
            const SingleActivator(
              LogicalKeyboardKey.keyP,
              control: true,
              shift: true,
            ),
          ),
        ),
        isNull,
      );
      await flush(tester, store.assign('app.openSettings', null));
      expect(store.effective['app.openSettings'], isEmpty);
      await flush(tester, store.reset('app.openSettings'));
      expect(
        ShortcutCodec.encode(store.effective['app.openSettings']!.single),
        'ctrl+,',
      );
      await flush(tester, store.reset());
      expect(appdata.settings['shortcutOverrides'], isEmpty);
      expect(appdata.settings['language'], 'en-US');
    },
  );

  testWidgets(
    'multiple bindings serialize edits, migrate legacy data and survive reload',
    (tester) async {
      const store = ShortcutStore();
      final file = File('${root.path}/appdata.json');
      // Simulate an existing installation of the single-string version.
      appdata.settings['shortcutOverrides'] = {
        'app.openSettings': 'ctrl+p',
        'reader.moveLeft': '',
      };
      await flush(tester, appdata.saveData(false));
      appdata.settings['shortcutOverrides'] = {};
      await flush(tester, appdata.loadDataForTesting(root.path));
      expect(store.effective['app.openSettings']!.map(ShortcutCodec.encode), [
        'ctrl+p',
      ]);
      expect(store.effective['reader.moveLeft'], isEmpty);
      await flush(
        tester,
        Future.wait([
          store.add('app.openSettings', ShortcutCodec.decode('ctrl+shift+p')!),
          store.add('app.openSettings', ShortcutCodec.decode('ctrl+shift+q')!),
        ]),
      );
      final expected = ['ctrl+p', 'ctrl+shift+p', 'ctrl+shift+q'];
      expect(
        store.effective['app.openSettings']!.map(ShortcutCodec.encode),
        expected,
      );
      final saved = jsonDecode(file.readAsStringSync()) as Map;
      expect(
        saved['settings']['shortcutOverrides']['app.openSettings'],
        expected,
      );
      expect(
        saved['settings']['shortcutOverrides']['reader.moveLeft'],
        <String>[],
      );
      appdata.settings['shortcutOverrides'] = {};
      await flush(tester, appdata.loadDataForTesting(root.path));
      expect(
        store.effective['app.openSettings']!.map(ShortcutCodec.encode),
        expected,
      );
      // Conflict with any binding, not just the first, rejects the whole edit.
      final conflict = await flush(
        tester,
        store.add('app.openSearch', ShortcutCodec.decode('ctrl+shift+q')!),
      );
      expect(conflict?.id, 'app.openSettings');
      expect(store.effective['app.openSearch']!.map(ShortcutCodec.encode), [
        'ctrl+f',
      ]);
      await flush(
        tester,
        store.add('reader.moveLeft', ShortcutCodec.decode('ctrl+shift+q')!),
      );
      expect(store.effective['reader.moveLeft']!.map(ShortcutCodec.encode), [
        'ctrl+shift+q',
      ]);
      await flush(
        tester,
        store.add('app.openSettings', ShortcutCodec.decode('ctrl+p')!),
      );
      expect(
        store.effective['app.openSettings']!.map(ShortcutCodec.encode),
        expected,
      );
      await flush(tester, store.remove('app.openSettings', 'ctrl+shift+p'));
      expect(store.effective['app.openSettings']!.map(ShortcutCodec.encode), [
        'ctrl+p',
        'ctrl+shift+q',
      ]);
      await flush(tester, store.assign('app.openSettings', null));
      expect(
        (jsonDecode(file.readAsStringSync())
            as Map)['settings']['shortcutOverrides']['app.openSettings'],
        <String>[],
      );
      await flush(tester, store.reset('app.openSettings'));
      expect(
        AppShortcutRegistry.overrides(
          appdata.settings['shortcutOverrides'],
        ).containsKey('app.openSettings'),
        false,
      );
      expect(store.effective['app.openSettings']!.map(ShortcutCodec.encode), [
        'ctrl+,',
      ]);
    },
  );

  testWidgets(
    'settings capture consumes chord, rejects conflict, Esc cancels, clear and reset work',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final chrome = DesktopChromeController();
      var opened = 0;
      chrome.bindGlobalActions(
        openSettings: () => opened++,
        openSearch: () {},
        navigate: (_) {},
        back: () {},
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GlobalShortcuts(
            chrome: chrome,
            child: const KeyboardShortcutsSettings(),
          ),
        ),
      );
      final row = find.byKey(const ValueKey('app.openSettings'));
      IconButton resetButton() => tester.widget<IconButton>(
        find.descendant(
          of: row,
          matching: find.widgetWithIcon(IconButton, Icons.restore),
        ),
      );
      // Resetting is available only once the bindings leave the default set.
      expect(resetButton().onPressed, isNull);
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Reset all shortcuts'),
            )
            .onPressed,
        isNull,
      );
      // Single binding removal replaced the old clear-all button.
      expect(
        find.descendant(of: row, matching: find.byTooltip('Clear shortcut')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('shortcut-add-app.openSettings')),
      );
      await tester.pump();
      await chord(tester, LogicalKeyboardKey.keyB);
      await flush(tester, appdata.updateSettings((_) {}));
      expect(
        find.text('Already used by “Toggle left sidebar”'),
        findsOneWidget,
      );
      expect(opened, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('Press a new shortcut…'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('shortcut-add-app.openSettings')),
      );
      await tester.pump();
      await chord(tester, LogicalKeyboardKey.keyP, shift: true);
      await flush(tester, appdata.updateSettings((_) {}));
      expect(find.text('Ctrl+Shift+P'), findsOneWidget);
      expect(resetButton().onPressed, isNotNull);
      expect(opened, 0);
      await chord(tester, LogicalKeyboardKey.keyP, shift: true);
      expect(opened, 1);
      expect(
        find.descendant(of: row, matching: find.text('Ctrl+,')),
        findsOneWidget,
      );
      await chord(tester, LogicalKeyboardKey.comma);
      expect(opened, 2, reason: 'Adding retains the original default');
      await tester.tap(
        find.byKey(const ValueKey('shortcut-binding-app.openSettings-ctrl+,')),
      );
      await tester.pump();
      await chord(tester, LogicalKeyboardKey.keyQ, shift: true);
      await flush(tester, appdata.updateSettings((_) {}));
      expect(
        find.descendant(of: row, matching: find.text('Ctrl+,')),
        findsNothing,
      );
      expect(find.text('Ctrl+Shift+P'), findsOneWidget);
      expect(find.text('Ctrl+Shift+Q'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(
            const ValueKey('shortcut-binding-app.openSettings-ctrl+shift+p'),
          ),
          matching: find.byTooltip('Remove shortcut'),
        ),
      );
      await flush(tester, appdata.updateSettings((_) {}));
      expect(find.text('Ctrl+Shift+P'), findsNothing);
      expect(find.text('Ctrl+Shift+Q'), findsOneWidget);
      await chord(tester, LogicalKeyboardKey.keyP, shift: true);
      expect(opened, 2);
      await chord(tester, LogicalKeyboardKey.keyQ, shift: true);
      expect(opened, 3);
      // Remove the last remaining binding through the chip's own delete.
      await tester.tap(
        find.descendant(of: row, matching: find.byTooltip('Remove shortcut')),
      );
      await flush(tester, appdata.updateSettings((_) {}));
      expect(
        find.descendant(of: row, matching: find.text('No shortcut')),
        findsOneWidget,
      );
      expect(resetButton().onPressed, isNotNull);
      await tester.tap(
        find.descendant(of: row, matching: find.byTooltip('Reset shortcut')),
      );
      await flush(tester, appdata.updateSettings((_) {}));
      expect(
        find.descendant(of: row, matching: find.text('Ctrl+,')),
        findsOneWidget,
      );
      expect(resetButton().onPressed, isNull);
      await tester.tap(
        find.byKey(const ValueKey('shortcut-add-app.openSettings')),
      );
      await tester.pump();
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      expect(find.text('Press a new shortcut…'), findsNothing);
      expect(shortcutCaptureOwner.value, isNull);
      await tester.tap(
        find.byKey(const ValueKey('shortcut-add-app.openSettings')),
      );
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      chrome.dispose();
    },
  );

  testWidgets(
    'shortcut row keeps name, keycap, add, clear and reset on one line',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final chrome = DesktopChromeController();
      chrome.bindGlobalActions(
        openSettings: () {},
        openSearch: () {},
        navigate: (_) {},
        back: () {},
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GlobalShortcuts(
            chrome: chrome,
            child: const KeyboardShortcutsSettings(),
          ),
        ),
      );
      await tester.pump();
      final row = find.byKey(const ValueKey('app.openSettings'));
      final name = find.descendant(
        of: row,
        matching: find.text('Open settings'),
      );
      final keycap = find.byKey(
        const ValueKey('shortcut-binding-app.openSettings-ctrl+,'),
      );
      final add = find.byKey(const ValueKey('shortcut-add-app.openSettings'));
      final reset = find.descendant(
        of: row,
        matching: find.byTooltip('Reset shortcut'),
      );
      expect(
        find.descendant(of: row, matching: find.byTooltip('Clear shortcut')),
        findsNothing,
      );
      final resetIcon = find.descendant(
        of: row,
        matching: find.widgetWithIcon(IconButton, Icons.restore),
      );
      expect(tester.widget<IconButton>(resetIcon).onPressed, isNull);
      // The add control is an icon button on the row, not a second-line
      // text button.
      expect(
        find.descendant(
          of: row,
          matching: find.widgetWithText(TextButton, 'Add shortcut'),
        ),
        findsNothing,
      );
      final centre = tester.getCenter(name).dy;
      for (final part in [keycap, add, reset]) {
        expect(part, findsOneWidget);
        expect(
          tester.getCenter(part).dy,
          moreOrLessEquals(centre, epsilon: 2),
          reason: '$part sits on the action name line',
        );
      }
      // The name column stays left of the keycap; the keycap left of the icons.
      expect(tester.getRect(name).right, lessThan(tester.getRect(keycap).left));
      expect(
        tester.getRect(keycap).right,
        lessThanOrEqualTo(tester.getRect(add).left),
      );
      // Row height stays close to a settings row, not a text field.
      expect(
        tester.getRect(row).height,
        lessThanOrEqualTo(AppSizes.settingsRowMinHeight + AppSpacing.lg),
      );
      await tester.tap(
        find.descendant(
          of: keycap,
          matching: find.byTooltip('Remove shortcut'),
        ),
      );
      await flush(tester, appdata.updateSettings((_) {}));
      final placeholder = find.descendant(
        of: row,
        matching: find.text('No shortcut'),
      );
      expect(placeholder, findsOneWidget);
      expect(
        tester.getCenter(placeholder).dy,
        moreOrLessEquals(centre, epsilon: 2),
      );
      // Resetting now has work to do; after it the default returns.
      expect(tester.widget<IconButton>(resetIcon).onPressed, isNotNull);
      await tester.tap(reset);
      await flush(tester, appdata.updateSettings((_) {}));
      expect(keycap, findsOneWidget);
      expect(tester.widget<IconButton>(resetIcon).onPressed, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      chrome.dispose();
    },
  );

  testWidgets(
    'macOS accelerators use effective registry values and respect capture and input',
    (tester) async {
      final chrome = DesktopChromeController();
      var opened = 0;
      chrome.bindGlobalActions(
        openSettings: () => opened++,
        openSearch: () {},
        navigate: (_) {},
        back: () {},
      );
      PlatformMenuItem item(String title) => DesktopApplicationMenuBar.menus(
        chrome,
        macOS: true,
      ).expand((m) => m.menus).firstWhere((i) => i.label == title);
      expect((item('Settings…').shortcut as SingleActivator).meta, true);
      appdata.settings['shortcutOverrides'] = {
        'app.openSettings': 'meta+shift+p',
        'app.openSearch': '',
      };
      expect(
        ShortcutCodec.encode(item('Settings…').shortcut as SingleActivator),
        'meta+shift+p',
      );
      expect(item('Search…').shortcut, isNull);
      var fullscreen = 0;
      chrome.setReaderActions(
        DesktopReaderActions(
          openSettings: () {},
          openChapters: () {},
          toggleThumbnails: () {},
          toggleFullscreen: () => fullscreen++,
        ),
      );
      expect(
        (item('Full Screen').shortcut as SingleActivator).trigger,
        LogicalKeyboardKey.f12,
      );
      item('Full Screen').onSelected!();
      expect(fullscreen, 1);
      shortcutCaptureOwner.value = Object();
      expect(item('Settings…').shortcut, isNull);
      shortcutCaptureOwner.value = null;
      chrome.setReaderActions(null);
      final beforeTyping = item('Settings…');
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TextField(autofocus: true))),
      );
      await tester.pump();
      expect(item('Settings…').shortcut, isNull);
      beforeTyping.onSelected!();
      expect(
        opened,
        0,
        reason: 'A stale native accelerator must not bypass the text guard',
      );
      item('Settings…').onSelected!();
      expect(
        opened,
        1,
        reason: 'An ordinary menu click remains available while typing',
      );
      await tester.pumpWidget(const SizedBox());
      chrome.dispose();
    },
  );

  testWidgets(
    'macOS quit binds Cmd+Q and shares the single windowManager close path',
    (tester) async {
      final chrome = DesktopChromeController();
      const channel = MethodChannel('window_manager');
      var closed = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'close') closed++;
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      expect(
        AppShortcutRegistry.resolve(
          null,
          macOS: true,
        )['app.quit']!.map(ShortcutCodec.encode),
        ['meta+q'],
      );
      expect(
        AppShortcutRegistry.resolve(null, macOS: false)['app.quit'],
        isEmpty,
        reason: 'Windows and Linux keep their system-provided quit paths',
      );
      PlatformMenuItem quit({bool macOS = true}) =>
          DesktopApplicationMenuBar.menus(chrome, macOS: macOS)
              .expand((m) => m.menus)
              .firstWhere((i) => i.label == 'Quit Venera-PC');
      expect(
        DesktopApplicationMenuBar.menus(
          chrome,
          macOS: true,
        ).expand((m) => m.menus).where((i) => i.label == 'Quit Venera-PC'),
        hasLength(1),
        reason: 'One visible quit entry after the native menu is replaced',
      );
      expect(
        ShortcutCodec.encode(quit().shortcut as SingleActivator),
        'meta+q',
      );
      expect(quit(macOS: false).shortcut, isNull);
      quit().onSelected!();
      await tester.pump();
      expect(closed, 1);
      AppShortcutRegistry.action('app.quit').runner(
        GlobalShortcutTarget(chrome),
        const KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.keyQ,
          logicalKey: LogicalKeyboardKey.keyQ,
          timeStamp: Duration.zero,
        ),
      );
      await tester.pump();
      expect(
        closed,
        2,
        reason: 'Menu and shortcut must use the same windowManager.close',
      );
      final capturing = quit();
      shortcutCaptureOwner.value = Object();
      expect(quit().shortcut, isNull);
      capturing.onSelected!();
      await tester.pump();
      expect(closed, 2, reason: 'Capture suspends the native accelerator');
      shortcutCaptureOwner.value = null;
      final beforeTyping = quit();
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TextField(autofocus: true))),
      );
      await tester.pump();
      expect(quit().shortcut, isNull);
      beforeTyping.onSelected!();
      await tester.pump();
      expect(closed, 2, reason: 'Typing must not quit via a stale accelerator');
      quit().onSelected!();
      await tester.pump();
      expect(closed, 3, reason: 'An explicit menu click still quits');
      await tester.pumpWidget(const SizedBox());
      chrome.dispose();
    },
  );

  testWidgets(
    'non-macOS title bar has no inline menu and F11 keeps fullscreen reachable',
    (tester) async {
      const channel = MethodChannel('window_manager');
      var fullscreen = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        switch (call.method) {
          case 'isMaximized':
            return false;
          case 'isFullScreen':
            return fullscreen;
          case 'setFullScreen':
            final args = call.arguments;
            fullscreen = args is Map
                ? args['isFullScreen'] as bool
                : args as bool;
            return null;
        }
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await tester.pumpWidget(const MaterialApp(home: WindowFrame(SizedBox())));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Application menu'), findsNothing);
      expect(find.byType(PopupMenuButton), findsNothing);
      expect(find.byIcon(Icons.menu), findsNothing);

      final chrome = DesktopChromeController();
      chrome.bindGlobalActions(
        openSettings: () {},
        openSearch: () {},
        navigate: (_) {},
        back: () {},
      );
      final focus = FocusNode();
      await tester.pumpWidget(
        MaterialApp(
          home: GlobalShortcuts(
            chrome: chrome,
            child: Focus(
              focusNode: focus,
              autofocus: true,
              child: const Scaffold(body: SizedBox()),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.f11);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      expect(
        fullscreen,
        true,
        reason: 'F11 replaces the removed inline Full Screen item',
      );
      await tester.pumpWidget(const SizedBox());
      focus.dispose();
      chrome.dispose();
    },
  );

  test('macOS MainMenu.xib keeps no competing quit accelerator', () {
    final xib = File('macos/Runner/Base.lproj/MainMenu.xib').readAsStringSync();
    expect(
      xib.contains('Quit APP_NAME'),
      false,
      reason: 'PlatformMenuBar replaces the whole native menu bar',
    );
    expect(xib.contains('keyEquivalent="q"'), false);
  });
}
