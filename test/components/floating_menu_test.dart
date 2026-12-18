import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/floating_menu.dart';
import 'package:venera_next/components/select.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/settings/reader_presets.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/reader_presets.dart';

Future<void> _pump(WidgetTester tester, Widget body) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: Center(child: body)),
    ),
  );
  await tester.pumpAndSettle();
}

ShapeDecoration _menuDecoration(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(find.byKey(const ValueKey('floating-menu')))
            .decoration
        as ShapeDecoration;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Select opens the floating menu surface with rounded highlight', (
    tester,
  ) async {
    var picked = -1;
    await _pump(
      tester,
      Select(
        current: 'Beta',
        values: const ['Alpha', 'Beta', 'Gamma'],
        onTap: (index) => picked = index,
      ),
    );
    final scheme = Theme.of(tester.element(find.byType(Select))).colorScheme;
    await tester.tap(find.byType(Select));
    await tester.pumpAndSettle();

    final decoration = _menuDecoration(tester);
    expect(decoration.color, scheme.contentSurfaceRaised);
    expect(decoration.shape, isA<RoundedSuperellipseBorder>());
    expect(
      (decoration.shape as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(AppRadius.lg),
    );
    expect(
      (decoration.shape as RoundedSuperellipseBorder).side,
      BorderSide(color: scheme.contentBorder, width: AppSizes.hairline),
    );
    expect(decoration.shadows, AppShadows.floating(scheme));

    final selected = tester.widget<Material>(
      find
          .descendant(
            of: find.byKey(const ValueKey('floating-menu-option-1')),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(selected.color, scheme.accentContainer);
    expect(selected.shape, appSuperellipse(radius: AppRadius.sm));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('floating-menu-option-1')),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Material>(
            find
                .descendant(
                  of: find.byKey(const ValueKey('floating-menu-option-0')),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color,
      Colors.transparent,
    );

    await tester.tap(find.widgetWithText(FloatingMenuItem, 'Gamma'));
    await tester.pumpAndSettle();
    expect(picked, 2);
    expect(find.byKey(const ValueKey('floating-menu')), findsNothing);
  });

  testWidgets('SelectField keeps a bordered raised field and floating menu', (
    tester,
  ) async {
    String? picked;
    const key = ValueKey('select-field');
    Widget field(String? Function()? onChanged) => SizedBox(
      width: 320,
      child: SelectField<String>(
        key: key,
        label: 'Preset',
        value: 'b',
        options: const [
          SelectFieldOption(value: '', label: 'None'),
          SelectFieldOption(value: 'a', label: 'Alpha'),
          SelectFieldOption(value: 'b', label: 'Beta'),
        ],
        onChanged: onChanged == null ? null : (value) => picked = value,
      ),
    );
    await _pump(tester, field(() => picked));
    final scheme = Theme.of(tester.element(find.byKey(key))).colorScheme;
    final material = tester.widget<Material>(
      find
          .descendant(of: find.byKey(key), matching: find.byType(Material))
          .first,
    );
    expect(material.color, scheme.contentSurfaceRaised);
    expect(
      material.shape,
      appSuperellipse(
        radius: AppRadius.md,
        side: BorderSide(color: scheme.contentBorder, width: AppSizes.hairline),
      ),
    );
    expect(find.text('Preset'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);

    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    final decoration = _menuDecoration(tester);
    expect(decoration.color, scheme.contentSurfaceRaised);
    expect(decoration.shape, isA<RoundedSuperellipseBorder>());
    expect(
      (decoration.shape as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(AppRadius.lg),
    );
    expect(decoration.shadows, AppShadows.floating(scheme));
    expect(
      tester
          .widget<Material>(
            find
                .descendant(
                  of: find.byKey(const ValueKey('floating-menu-option-2')),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color,
      scheme.accentContainer,
    );
    await tester.tap(find.widgetWithText(FloatingMenuItem, 'Alpha'));
    await tester.pumpAndSettle();
    expect(picked, 'a');

    await _pump(tester, field(null));
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('floating-menu')), findsNothing);
  });

  testWidgets('ReaderPresetSelector uses the same field and menu surface', (
    tester,
  ) async {
    appdata.settings['readerModePresets'] = [
      {
        'id': 'preset-a',
        'name': 'Strip',
        'values': <String, dynamic>{},
        'modeBehavior': 'fixed',
      },
    ];
    appdata.settings['readerPresetSelections'] = <String, dynamic>{};
    appdata.settings['readerPresetBindings'] = <String, dynamic>{};
    App.dataPath = App.cachePath = Directory.systemTemp.path;
    await _pump(
      tester,
      const SizedBox(
        width: 320,
        child: ReaderPresetSelector(
          store: ReaderPresetStore(),
          onChanged: _ignore,
        ),
      ),
    );
    expect(find.text('Preset'), findsOneWidget);
    final scheme = Theme.of(
      tester.element(find.byType(SelectField<String>)),
    ).colorScheme;
    await tester.tap(find.byType(SelectField<String>));
    await tester.pumpAndSettle();
    final decoration = _menuDecoration(tester);
    expect(decoration.color, scheme.contentSurfaceRaised);
    expect(decoration.shape, isA<RoundedSuperellipseBorder>());
    expect(
      (decoration.shape as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(AppRadius.lg),
    );
    expect(decoration.shadows, AppShadows.floating(scheme));
    expect(find.widgetWithText(FloatingMenuItem, 'Strip'), findsOneWidget);
    expect(find.widgetWithText(FloatingMenuItem, 'None'), findsOneWidget);
  });
}

void _ignore(String _) {}
