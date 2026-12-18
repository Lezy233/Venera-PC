import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/settings/setting_components.dart';
import 'package:venera_next/features/settings/settings_page.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/translations.dart';

/// Wide enough for the two-pane settings shell.
const _wide = 1200.0;

/// Below [Breakpoints.compactMaxWidth], so settings is a single column.
const _compact = 400.0;

late Directory _dataRoot;

Future<void> _openSettings(
  WidgetTester tester,
  double width, {
  String language = 'en-US',
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  appdata.settings['language'] = language;
  await AppTranslation.init();
  addTearDown(() {
    appdata.settings['language'] = 'en-US';
    AppTranslation.translations = const {};
  });
  await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
  await tester.pumpAndSettle();
}

Finder get _searchField => find.byType(TextField);

/// The results list replaces the category list in the sidebar.
Finder _result(String text) =>
    find.descendant(of: find.byType(ListView), matching: find.text(text));

Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(_searchField, query);
  await tester.pumpAndSettle();
}

/// The settings row titled [title] in the page on the right, if it is built.
Finder _row(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(SettingRow));

/// The alpha of the arrival mark on [row]: the row's flat `accentContainer`
/// wash, which no control inside a settings row paints at that opacity.
double? _markAlpha(WidgetTester tester, Finder row, Color accentContainer) {
  for (final box in tester.widgetList<DecoratedBox>(
    find.descendant(of: row, matching: find.byType(DecoratedBox)),
  )) {
    final decoration = box.decoration;
    if (decoration is! BoxDecoration) continue;
    final color = decoration.color;
    if (color == null) continue;
    if (color.a == 0 || color.a > AppOpacity.selectedContainer) continue;
    if (color.withValues(alpha: 1) != accentContainer.withValues(alpha: 1)) {
      continue;
    }
    return color.a;
  }
  return null;
}

void main() {
  setUp(() {
    _dataRoot = Directory.systemTemp.createTempSync('settings-search-test-');
    App.dataPath = _dataRoot.path;
  });

  tearDown(() {
    _dataRoot.deleteSync(recursive: true);
  });

  testWidgets('typing filters the sidebar and clearing restores categories', (
    tester,
  ) async {
    await _openSettings(tester, _wide);
    expect(find.text('Explore & Search'), findsOneWidget);
    expect(find.text('Keyboard shortcuts'), findsOneWidget);

    await _search(tester, 'motion');

    // The results replace the category list; each row names its category.
    expect(find.text('Explore & Search'), findsNothing);
    expect(_result('Reduce motion'), findsOneWidget);
    expect(_result('Appearance & Layout'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();

    expect(_result('Reduce motion'), findsNothing);
    expect(find.text('Explore & Search'), findsOneWidget);
    expect(find.text('Keyboard shortcuts'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a query with no match says so instead of listing nothing', (
    tester,
  ) async {
    await _openSettings(tester, _wide);

    await _search(tester, 'zzzz');

    expect(find.text('No settings found'), findsOneWidget);
    expect(find.byType(ListView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Chinese alias finds the row and reveals it on its page', (
    tester,
  ) async {
    await _openSettings(tester, _wide, language: 'zh-CN');
    // The landing page is Reading; the target lives on Appearance & Layout.
    expect(find.text('阅读'), findsWidgets);

    await _search(tester, '标签栏');

    expect(_result('标签栏位置'), findsOneWidget);
    expect(_result('外观与布局'), findsOneWidget);

    await tester.tap(_result('标签栏位置'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));

    // The right pane switched to the category of the result.
    final title = find.descendant(
      of: find.byType(SettingRow),
      matching: find.text('标签栏位置'),
    );
    expect(title, findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SettingRow),
        matching: find.text('关闭标签后'),
      ),
      findsOneWidget,
      reason: 'Appearance & Layout is the page on the right',
    );

    // The row was scrolled into the viewport and marked on arrival.
    final row = _row('标签栏位置');
    final viewport = tester.getRect(find.byType(CustomScrollView).last);
    final rowRect = tester.getRect(row);
    expect(rowRect.top, greaterThanOrEqualTo(viewport.top));
    expect(rowRect.bottom, lessThanOrEqualTo(viewport.bottom));
    final accent = Theme.of(
      tester.element(find.byType(SettingsPage)),
    ).colorScheme.accentContainer;
    expect(_markAlpha(tester, row, accent), isNotNull);

    // The mark fades out again instead of staying on the row.
    await tester.pumpAndSettle();
    expect(_markAlpha(tester, row, accent), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an option value finds the setting that offers it', (
    tester,
  ) async {
    await _openSettings(tester, _wide, language: 'zh-CN');

    // 「详细」is a value of the comic tile display mode, not part of a title.
    await _search(tester, '详细');

    expect(_result('漫画缩略图的显示模式'), findsOneWidget);
    // Every hit names the category it belongs to.
    expect(_result('发现与搜索'), findsWidgets);

    await tester.tap(_result('漫画缩略图的显示模式'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(SettingRow),
        matching: find.text('漫画缩略图的显示模式'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a deep row past the build cache is scrolled into view', (
    tester,
  ) async {
    await _openSettings(tester, _wide);
    // The last row of the Reading page sits far below the first screenful and
    // is not built until the reveal seeks down to it.
    expect(_row('Number of images preloaded'), findsNothing);

    await _search(tester, 'preloaded');
    expect(_result('Number of images preloaded'), findsOneWidget);

    await tester.tap(_result('Number of images preloaded'));
    await tester.pumpAndSettle();

    final row = _row('Number of images preloaded');
    expect(row, findsOneWidget);
    final viewport = tester.getRect(find.byType(CustomScrollView).last);
    final rowRect = tester.getRect(row);
    expect(rowRect.top, greaterThanOrEqualTo(viewport.top));
    expect(rowRect.bottom, lessThanOrEqualTo(viewport.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact opens the result in its own detail page', (
    tester,
  ) async {
    await _openSettings(tester, _compact);

    await _search(tester, 'tab bar position');
    expect(_result('Tab bar position'), findsOneWidget);

    await tester.tap(_result('Tab bar position'));
    await tester.pumpAndSettle();

    // The category page is pushed as its own route and its row is visible.
    expect(find.text('Appearance & Layout'), findsWidgets);
    final row = _row('Tab bar position');
    expect(row, findsOneWidget);
    final viewport = tester.getRect(find.byType(CustomScrollView).last);
    final rowRect = tester.getRect(row);
    expect(rowRect.top, greaterThanOrEqualTo(viewport.top));
    expect(rowRect.bottom, lessThanOrEqualTo(viewport.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ctrl+K focuses the search field and Escape clears it', (
    tester,
  ) async {
    await _openSettings(tester, _compact);
    expect(tester.widget<TextField>(_searchField).focusNode!.hasFocus, isFalse);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    expect(tester.widget<TextField>(_searchField).focusNode!.hasFocus, isTrue);

    await _search(tester, 'motion');
    expect(_result('Reduce motion'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(_searchField).controller!.text, isEmpty);
    expect(find.text('Keyboard shortcuts'), findsOneWidget);
    expect(tester.widget<TextField>(_searchField).focusNode!.hasFocus, isFalse);
    expect(tester.takeException(), isNull);
  });
}
