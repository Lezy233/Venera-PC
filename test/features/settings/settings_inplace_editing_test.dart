import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/pop_up_widget.dart';
import 'package:venera_next/components/settings_save_state.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/settings/logs.dart';
import 'package:venera_next/features/settings/setting_components.dart';
import 'package:venera_next/features/settings/settings_page.dart';
import 'package:venera_next/features/settings/settings_panel.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/log.dart';
import 'package:venera_next/routing/app_navigation.dart';

Future<void> _open(
  WidgetTester tester,
  double width, {
  int category = 4,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: appNavigation.rootNavigatorKey,
      home: SettingsPage(initialPage: category),
    ),
  );
  await tester.pumpAndSettle();
  if (width < 720) {
    await tester.tap(find.text(category == 4 ? 'Network' : 'Explore & Search'));
    await tester.pumpAndSettle();
  }
}

Future<void> _tapEntry(WidgetTester tester, Finder entry) async {
  if (entry.evaluate().isEmpty) {
    // The category page is a lazily built sliver list: at narrow widths the
    // requested row can sit beyond the build cache until scrolled into view.
    await tester.dragUntilVisible(
      entry,
      find.byType(CustomScrollView).first,
      const Offset(0, -120),
    );
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(entry);
  await tester.pumpAndSettle();
  await tester.tap(entry);
  await tester.pumpAndSettle();
}

Finder get _panel => find.byType(SettingsPanel);
Finder get _closeButton =>
    find.descendant(of: _panel, matching: find.byTooltip('Close'));

SettingsSaveState _owner(WidgetTester tester) => tester
    .element(find.text('Direct'))
    .findAncestorStateOfType<SettingsSaveState>()!;

void main() {
  setUp(() {
    final proxy = appdata.settings['proxy'];
    appdata.settings['proxy'] = 'direct';
    final muted = Log.isMuted;
    Log.isMuted = true;
    addTearDown(() {
      appdata.settings['proxy'] = proxy;
      Log.isMuted = muted;
    });
  });

  for (final width in [720.0, 1280.0]) {
    for (final entry in [
      ('Proxy', 4),
      ('DNS Overrides', 4),
      ('Explore Pages', 2),
      ('Category Pages', 2),
      ('Network Favorite Pages', 2),
      ('Search Sources', 2),
      ('Keyword blocking', 2),
      ('Comment keyword blocking', 2),
    ]) {
      testWidgets('${entry.$1} opens in the floating panel at $width', (
        tester,
      ) async {
        await _open(tester, width, category: entry.$2);
        await _tapEntry(
          tester,
          find.widgetWithText(PopupWindowSetting, entry.$1),
        );
        expect(_panel, findsOneWidget);
        // Third-level settings never enter the right pane's page stack.
        expect(
          find.descendant(
            of: find.byType(SettingsPage),
            matching: find.byType(SettingsPanel),
          ),
          findsNothing,
        );
        final rightPane = tester.state<NavigatorState>(
          find.descendant(
            of: find.byType(SettingsPage),
            matching: find.byType(Navigator),
          ),
        );
        expect(rightPane.canPop(), isFalse);
        // The panel header carries the title and the close action.
        final surface = tester.getRect(find.byKey(surfaceKey));
        final title = find.descendant(
          of: _panel,
          matching: find.text(entry.$1),
        );
        expect(title, findsWidgets);
        expect(tester.getTopLeft(title.first).dy, lessThan(surface.top + 60));
        expect(_closeButton, findsOneWidget);
        // Floating geometry: ≤ 640 wide, ≤ 80% of the window, centered.
        expect(surface.width, lessThanOrEqualTo(640));
        expect(surface.height, lessThanOrEqualTo(900 * 0.8));
        expect(surface.center.dx, closeTo(width / 2, 0.5));
        expect(PopupIndicatorWidget.maybeOf(tester.element(_panel)), isNotNull);
        // The floating settings panel paints superellipse corners with the
        // unchanged `AppRadius.lg` (`design-spec.md` §1, §2.2).
        final panelMaterial = tester.widget<Material>(
          find.descendant(
            of: find.byType(SettingsPanel),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Material &&
                  widget.shape is RoundedSuperellipseBorder &&
                  (widget.shape! as RoundedSuperellipseBorder).borderRadius ==
                      BorderRadius.circular(AppRadius.lg),
            ),
          ),
        );
        expect(
          (panelMaterial.shape! as RoundedSuperellipseBorder).borderRadius,
          BorderRadius.circular(AppRadius.lg),
        );
        expect(appNavigation.rootNavigatorKey.currentState!.canPop(), isTrue);
        expect(find.text('Settings'), findsOneWidget);
        await tester.tap(_closeButton);
        await tester.pumpAndSettle();
        expect(_panel, findsNothing);
        expect(
          find.widgetWithText(PopupWindowSetting, entry.$1),
          findsOneWidget,
        );
        expect(appNavigation.rootNavigatorKey.currentState!.canPop(), isFalse);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final width in [600.0, 719.0]) {
    testWidgets('compact panel fills the window at $width', (tester) async {
      await _open(tester, width);
      await _tapEntry(tester, find.widgetWithText(PopupWindowSetting, 'Proxy'));
      final surface = tester.getRect(find.byKey(surfaceKey));
      expect(surface.width, width);
      expect(surface.height, 900);
      expect(_closeButton, findsOneWidget);
      await tester.tap(_closeButton);
      await tester.pumpAndSettle();
      expect(_panel, findsNothing);
      expect(find.widgetWithText(PopupWindowSetting, 'Proxy'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('escape closes the floating panel', (tester) async {
    await _open(tester, 1280);
    await _tapEntry(tester, find.widgetWithText(PopupWindowSetting, 'Proxy'));
    expect(_panel, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_panel, findsNothing);
    expect(appNavigation.rootNavigatorKey.currentState!.canPop(), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping the barrier closes the floating panel', (tester) async {
    await _open(tester, 1280);
    await _tapEntry(tester, find.widgetWithText(PopupWindowSetting, 'Proxy'));
    final surface = tester.getRect(find.byKey(surfaceKey));
    await tester.tapAt(Offset(surface.left / 2, surface.center.dy));
    await tester.pumpAndSettle();
    expect(_panel, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('panel-internal navigation stays inside the panel', (
    tester,
  ) async {
    await _open(tester, 1280, category: 7);
    await _tapEntry(tester, find.widgetWithText(CallbackSetting, 'Debug'));
    expect(_panel, findsOneWidget);
    expect(
      find.descendant(of: _panel, matching: find.text('Debug')),
      findsWidgets,
    );
    // The log entry pushes a page inside the panel, not on the shell stack.
    await _tapEntry(tester, find.widgetWithText(CallbackSetting, 'Open Log'));
    expect(_panel, findsOneWidget);
    expect(find.byType(LogsPage), findsOneWidget);
    expect(appNavigation.rootNavigatorKey.currentState!.canPop(), isTrue);
    final back = find.descendant(
      of: find.byType(LogsPage),
      matching: find.byTooltip('Back'),
    );
    expect(back, findsOneWidget);
    await tester.tap(back);
    await tester.pumpAndSettle();
    // Back returns to the panel's own level instead of leaving the panel.
    expect(find.byType(LogsPage), findsNothing);
    expect(_panel, findsOneWidget);
    expect(find.text('JS Evaluator'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('proxy validation stays in the panel and close waits for saves', (
    tester,
  ) async {
    await _open(tester, 1280);
    await _tapEntry(tester, find.widgetWithText(PopupWindowSetting, 'Proxy'));
    await tester.tap(find.text('Manual'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Host'),
      'localhost',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Port'),
      'invalid',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Port must be a number'), findsOneWidget);
    expect(_panel, findsOneWidget);

    final owner = _owner(tester);
    final pending = Completer<void>();
    final saving = owner.saveSetting('test', () => pending.future);
    await tester.pump();
    await tester.tap(_closeButton);
    await tester.pump();
    expect(_panel, findsOneWidget);
    pending.complete();
    await tester.pump();
    expect(await saving, isTrue);
    await tester.pumpAndSettle();
    expect(_panel, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
