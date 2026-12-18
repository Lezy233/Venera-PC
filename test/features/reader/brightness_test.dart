import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/reader/brightness.dart';
import 'package:venera_next/features/reader/brightness_policy.dart';
import 'package:venera_next/features/settings/setting_components.dart';

void main() {
  group('reader brightness', () {
    test('normalizes missing and out-of-range values', () {
      expect(normalizeReaderBrightness(null), defaultReaderBrightness);
      expect(normalizeReaderBrightness(5), readerBrightnessMin);
      expect(normalizeReaderBrightness(120), readerBrightnessMax);
      expect(normalizeReaderBrightness(42.6), 43);
    });

    test('maps brightness to a black overlay opacity', () {
      expect(readerBrightnessOverlayOpacity(enabled: false, brightness: 20), 0);
      expect(readerBrightnessOverlayOpacity(enabled: true, brightness: 100), 0);
      expect(
        readerBrightnessOverlayOpacity(enabled: true, brightness: 50),
        0.5,
      );
      expect(
        readerBrightnessOverlayOpacity(enabled: true, brightness: 20),
        0.8,
      );
    });
  });

  testWidgets('brightness overlay does not intercept reader gestures', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 200,
          height: 200,
          child: ReaderBrightnessOverlay(enabled: true, brightness: 50),
        ),
      ),
    );

    expect(find.byType(IgnorePointer), findsOneWidget);
    expect(
      tester.widget<IgnorePointer>(find.byType(IgnorePointer)).ignoring,
      isTrue,
    );
    expect(
      tester.widget<ColoredBox>(find.byType(ColoredBox)).color,
      Colors.black.withValues(alpha: 0.5),
    );
  });

  testWidgets('brightness control exposes the configured range', (
    tester,
  ) async {
    bool? enabledValue;
    int? brightnessValue;
    int? brightnessEndValue;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 280,
            child: ReaderBrightnessControl(
              enabled: true,
              brightness: 50,
              onEnabledChanged: (value) => enabledValue = value,
              onBrightnessChanged: (value) => brightnessValue = value,
              onBrightnessChangeEnd: (value) => brightnessEndValue = value,
              compact: true,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(Switch));
    expect(enabledValue, isFalse);

    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.min, readerBrightnessMin);
    expect(slider.max, readerBrightnessMax);
    expect(slider.value, 50);
    slider.onChanged!(75);
    slider.onChangeEnd!(70);
    expect(brightnessValue, 75);
    expect(brightnessEndValue, 70);
    expect(tester.takeException(), isNull);
  });

  testWidgets('night dimming switch keeps the settings control column edge', (
    tester,
  ) async {
    const width = 800.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ReaderBrightnessControl(
                    enabled: true,
                    brightness: 50,
                    onEnabledChanged: (_) {},
                    onBrightnessChanged: (_) {},
                  ),
                  SettingRow(
                    title: 'Neighbour row',
                    control: Switch(value: false, onChanged: (_) {}),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final dimming = find.descendant(
      of: find.byType(ReaderBrightnessControl),
      matching: find.byType(Switch),
    );
    final neighbour = find.descendant(
      of: find.byType(SettingRow),
      matching: find.byType(Switch),
    );
    expect(dimming, findsOneWidget);
    expect(neighbour, findsOneWidget);
    // Same trailing edge as the neighbouring row's switch, which is the
    // trailing edge of the shared control column (`design-spec.md` §7.2).
    expect(tester.getRect(dimming).right, width - AppSpacing.lg);
    expect(tester.getRect(dimming).right, tester.getRect(neighbour).right);
    expect(tester.takeException(), isNull);
  });

  testWidgets('night dimming toggles once from the row and once from the row '
      'switch', (tester) async {
    final changes = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            child: ReaderBrightnessControl(
              enabled: false,
              brightness: 50,
              onEnabledChanged: changes.add,
              onBrightnessChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    // Whole-row tap, like a `SwitchSetting` row.
    await tester.tap(find.text('Night dimming'));
    expect(changes, [true]);
    // The switch keeps its own tap and never toggles twice through the row.
    await tester.tap(find.byType(Switch));
    expect(changes, [true, true]);
    expect(tester.takeException(), isNull);
  });
}
