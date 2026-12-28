import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/appbar.dart';
import 'package:venera_next/components/floating_nav_scope.dart';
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

  /// The category column is a nested panel at the content's top-left corner,
  /// so the folded floating nav capsule shares its row (`design-spec.md` §4).
  /// While the capsule is on screen the column yields its width on the leading
  /// side; once the capsule leaves, the column keeps its own leading edge.
  Widget capsuleHost(bool visible) => FloatingNavScope(
    visible: visible,
    child: const MaterialApp(home: SettingsPage()),
  );

  testWidgets('the settings header leading avoidance scales continuously with '
      'capsuleProgress', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget progressHost(double progress) => FloatingNavScope(
      visible: progress == 1,
      capsuleProgress: progress,
      child: const MaterialApp(home: SettingsPage()),
    );

    await tester.pumpWidget(progressHost(0));
    await tester.pump();
    final zeroLeft = tester.getRect(find.text('Settings')).left;
    await tester.pumpWidget(progressHost(0.5));
    await tester.pump();
    final halfLeft = tester.getRect(find.text('Settings')).left;
    expect(halfLeft - zeroLeft, closeTo(88, 1e-6));
    await tester.pumpWidget(progressHost(1));
    await tester.pump();
    final fullLeft = tester.getRect(find.text('Settings')).left;
    expect(fullLeft - halfLeft, closeTo(88, 1e-6));
    expect(tester.takeException(), isNull);
  });

  for (final (name, width, hasBack) in [
    ('two-pane', 1200.0, false),
    ('compact', 600.0, true),
  ]) {
    testWidgets('the $name settings column clears the floating capsule and '
        'restores its leading edge', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(capsuleHost(true));
      await tester.pump();
      await tester.pump();

      // The capsule occupies the leading 176 of the row.
      final capsuleRight = AppSpacing.sm + AppSizes.floatingNavWidth;
      expect(AppSizes.floatingNavLeadingInset, 176);
      final title = tester.getRect(find.text('Settings'));
      expect(title.left, greaterThanOrEqualTo(capsuleRight));
      if (hasBack) {
        final back = tester.getRect(find.byTooltip('Back'));
        expect(back.left, greaterThanOrEqualTo(capsuleRight));
        expect(back.center.dy, title.center.dy);
      } else {
        expect(find.byTooltip('Back'), findsNothing);
      }

      // The capsule leaves: the header returns to its own leading edge.
      await tester.pumpWidget(capsuleHost(false));
      await tester.pump();
      await tester.pump();
      expect(
        tester.getRect(find.text('Settings')).left,
        lessThan(capsuleRight),
      );
      if (hasBack) {
        expect(find.byTooltip('Back'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'the two-pane content pane yields nothing for the capsule while the '
    'category column keeps its yield',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(capsuleHost(true));
      await tester.pump();
      await tester.pump();

      // The category column still starts at the content's leading edge, so its
      // title clears the capsule exactly as before (`design-spec.md` §4).
      final capsuleRight = AppSpacing.sm + AppSizes.floatingNavWidth;
      final columnTitle = tester.getRect(find.text('Settings'));
      expect(columnTitle.left, greaterThanOrEqualTo(capsuleRight));

      // The content pane starts after the 280 category column plus its 1px
      // divider, past the capsule's trailing edge, so its own header overlaps
      // nothing and yields nothing — no extra leading indent.
      final paneLeft = AppSizes.settingsSidebarWidth + AppSizes.hairline;
      expect(paneLeft, 281);
      final leadingYield = tester.renderObject<RenderFloatingNavLeadingYield>(
        find.byType(FloatingNavLeadingYield),
      );
      expect(leadingYield.inset, 0);
      expect(leadingYield.yieldedWidth, 0);
      // The row band itself already lies past the capsule.
      final band = tester.getRect(find.byType(FloatingNavLeadingYield));
      expect(band.left, greaterThanOrEqualTo(paneLeft));
      expect(band.left, greaterThan(capsuleRight));
      // The title keeps only the row's own leading gap (8) and the lead-in
      // after the empty leading slot (16) — no capsule indent on top.
      final paneTitle = tester.getRect(
        find.descendant(
          of: find.byType(SliverAppbar),
          matching: find.text('Reading'),
        ),
      );
      expect(paneTitle.left, band.left + AppSpacing.sm + AppSpacing.lg);
      expect(
        paneTitle.left,
        lessThan(band.left + AppSizes.floatingNavLeadingInset),
      );

      // Without the capsule nothing is yielded either.
      await tester.pumpWidget(capsuleHost(false));
      await tester.pump();
      await tester.pump();
      expect(
        tester
            .renderObject<RenderFloatingNavLeadingYield>(
              find.byType(FloatingNavLeadingYield),
            )
            .yieldedWidth,
        0,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a compact single column keeps the full capsule yield', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(capsuleHost(true));
    await tester.pump();
    await tester.pump();

    // Single column: the category column is the page, so it stays at the
    // content's leading edge and keeps the whole capsule inset.
    expect(find.byType(FloatingNavLeadingYield), findsNothing);
    final capsuleRight = AppSpacing.sm + AppSizes.floatingNavWidth;
    expect(
      tester.getRect(find.text('Settings')).left,
      greaterThanOrEqualTo(capsuleRight),
    );
    expect(tester.takeException(), isNull);
  });
}
