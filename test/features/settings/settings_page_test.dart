import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/settings/settings.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/widget_utils.dart';

void main() {
  // The default landing category is Reading, whose page reads the reader
  // preset recovery state under the app data directory.
  late Directory dataRoot;

  setUp(() {
    dataRoot = Directory.systemTemp.createTempSync('settings-page-test-');
    App.dataPath = dataRoot.path;
  });

  tearDown(() {
    dataRoot.deleteSync(recursive: true);
  });

  testWidgets('settings keeps statistics and debug out of the main list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));

    expect(find.text('Reading statistics'), findsNothing);
    expect(find.text('Debug'), findsNothing);
    expect(find.text('Explore & Search'), findsOneWidget);
    expect(find.text('About & Advanced'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings stays single column at 600', (tester) async {
    tester.view.physicalSize = const Size(600, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));

    expect(find.text('Reading statistics'), findsNothing);
    expect(find.text('Debug'), findsNothing);
    expect(find.text('Reading Mode'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('two-pane settings drops the column back button', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.pump();

    // Two-pane settings never navigate back out of the category column, and
    // inside the workspace shell the shell owns that back action instead.
    // See `design-spec.md` §7.1, §7.2.
    expect(find.byTooltip('Back'), findsNothing);
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact single column keeps the settings back button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.pump();

    // No desktop shell in compact single-column navigation.
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in <double>[1000, 1400]) {
    testWidgets('settings lands on the first category at ${width.toInt()}', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
      await tester.pump();

      expect(find.text('Reading statistics'), findsNothing);
      expect(find.text('Debug'), findsNothing);
      expect(find.text('Reading Mode'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'selected category is an inset rounded block without a side bar',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
      await tester.pump();

      final selected = find.byKey(const ValueKey('settings-category-0'));
      final category = find.byKey(const ValueKey('settings-category-1'));
      expect(selected, findsOneWidget);
      expect(category, findsOneWidget);
      final scheme = Theme.of(tester.element(selected)).colorScheme;
      final radius = BorderRadius.circular(AppRadius.md);
      // Superellipse corners with the unchanged `AppRadius.md`
      // (`design-spec.md` §1, §2.2).
      final shape = appSuperellipse(radius: AppRadius.md);

      final selectedMaterial = tester.widget<Material>(
        find.ancestor(of: selected, matching: find.byType(Material)).first,
      );
      expect(
        selectedMaterial.color,
        scheme.accentContainer.toOpacity(AppOpacity.selectedContainer),
      );
      expect(selectedMaterial.shape, shape);
      expect(
        (selectedMaterial.shape! as RoundedSuperellipseBorder).borderRadius,
        radius,
      );
      expect(
        tester.widget<SizedBox>(selected).height,
        AppSizes.settingsCategoryHeight,
      );

      final unselectedMaterial = tester.widget<Material>(
        find.ancestor(of: category, matching: find.byType(Material)).first,
      );
      expect(unselectedMaterial.color, Colors.transparent);
      expect(unselectedMaterial.shape, shape);
      expect(
        (unselectedMaterial.shape! as RoundedSuperellipseBorder).borderRadius,
        radius,
      );

      // The clickable row carries the hover overlay and no leading color bar.
      final ink = tester.widget<InkWell>(
        find
            .ancestor(
              of: selected,
              matching: find.byWidgetPredicate((w) => w is InkWell),
            )
            .first,
      );
      expect(
        ink.hoverColor,
        scheme.onSurface.withValues(alpha: AppOpacity.hover),
      );
      expect(
        find.descendant(
          of: find
              .ancestor(of: selected, matching: find.byType(Material))
              .first,
          matching: find.byType(AnimatedContainer),
        ),
        findsNothing,
      );
      for (final box in tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find
              .ancestor(of: selected, matching: find.byType(Material))
              .first,
          matching: find.byType(DecoratedBox),
        ),
      )) {
        final decoration = box.decoration;
        if (decoration is BoxDecoration && decoration.border is Border) {
          expect(
            (decoration.border as Border).left.width,
            isNot(AppSizes.settingsSelectedIndicatorWidth),
          );
        }
      }

      // Inset block: horizontal `AppSpacing.sm` from the category column edge.
      final column = find.ancestor(
        of: selected,
        matching: find.byType(ListView),
      );
      final columnRect = tester.getRect(column.first);
      final rowRect = tester.getRect(selected);
      expect(rowRect.left - columnRect.left, AppSpacing.sm);
      expect(columnRect.right - rowRect.right, AppSpacing.sm);
      expect(tester.takeException(), isNull);
    },
  );
}
