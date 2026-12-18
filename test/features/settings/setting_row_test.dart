import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/floating_menu.dart';
import 'package:venera_next/components/select.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/settings/setting_components.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/app_data_operations.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/preferences.dart';
import 'package:venera_next/foundation/reader_preferences.dart';

Future<void> _flush(WidgetTester tester, Future<void> operation) async {
  var finished = false;
  Object? failure;
  operation.then(
    (_) => finished = true,
    onError: (Object error) {
      failure = error;
      finished = true;
    },
  );
  for (var i = 0; i < 500 && !finished; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(finished, isTrue, reason: 'The real save must finish');
  expect(failure, isNull);
  await operation;
  await tester.pump();
}

const _switchKey = 'showPageNumberInReader';
const _modeKey = 'settingRowTestMode';
const _targetKey = 'settingRowTestTarget';
const _switchRowKey = 'settingRowTestSwitch';
const _threeKey = 'settingRowTestThree';

/// Snapshots the settings touched by these tests and points appdata at a
/// throwaway data directory so real saves stay local.
Directory _prepare() {
  final root = Directory.systemTemp.createTempSync('setting-row-');
  final previousPath = App.dataPath;
  final previousCache = App.cachePath;
  App.dataPath = App.cachePath = root.path;
  final previous = jsonDecode(jsonEncode(appdata.toJson()['settings'])) as Map;
  appdata.settings[_switchKey] = false;
  appdata.settings[_modeKey] = 'detailed';
  appdata.settings[_targetKey] = 'a';
  appdata.settings[_switchRowKey] = false;
  appdata.settings[_threeKey] = 'left';
  appdata.settings['deviceSpecificSettings'] = <String, dynamic>{};
  appdata.settings['disableSyncFields'] = '';
  addTearDown(() {
    previous.forEach((key, value) => appdata.settings[key] = value);
    App.dataPath = previousPath;
    App.cachePath = previousCache;
    root.deleteSync(recursive: true);
  });
  return root;
}

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  group('SettingRow', () {
    Future<void> pumpRow(WidgetTester tester, double width) async {
      await tester.pumpWidget(
        _host(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: const SettingRow(
                title: 'Label',
                subtitle: 'Hint',
                control: Text('Control'),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('aligns controls to the trailing edge of the control column', (
      tester,
    ) async {
      for (final width in [800.0, 600.0]) {
        await pumpRow(tester, width);
        final label = tester.getRect(find.text('Label'));
        final control = tester.getRect(find.text('Control'));
        // Same line: the control follows the label column instead of wrapping.
        expect(
          control.top,
          lessThan(tester.getBottomLeft(find.text('Hint')).dy),
        );
        expect(control.left, greaterThan(label.left));
        // The control column is fixed, so its trailing edge only depends on
        // the row width, never on how long the label happens to be.
        expect(control.right, width - AppSpacing.lg);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'pins switches and segmented controls to the same trailing edge',
      (tester) async {
        const width = 800.0;
        _prepare();
        await tester.pumpWidget(
          _host(
            Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SwitchSetting.preference(
                      title: 'Switch row',
                      preference: const BoolPreference(_switchRowKey, false),
                    ),
                    SelectSetting.preference(
                      title: 'Three short options',
                      preference: const StringPreference(_threeKey, 'left'),
                      optionTranslation: const {
                        'left': 'Left',
                        'bottom': 'Bottom',
                        'right': 'Right',
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        // The segmented control fills the whole fixed control column.
        final segmented = find.byWidgetPredicate(
          (widget) =>
              widget is Row &&
              widget.children.length == 3 &&
              widget.children.every((child) => child is Expanded),
        );
        expect(segmented, findsOneWidget);
        final segmentedRect = tester.getRect(segmented);
        expect(
          segmentedRect.width,
          AppSizes.settingsControlColumnWidth -
              2 * AppSpacing.xs -
              2 * AppSizes.hairline,
        );
        expect(
          segmentedRect.right,
          width - AppSpacing.lg - AppSpacing.xs - AppSizes.hairline,
        );
        // The switch hugs the very same trailing edge instead of sitting in the
        // middle of the row.
        expect(
          tester.getRect(find.byType(Switch)).right,
          width - AppSpacing.lg,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('stacks label and control below the stacking width', (
      tester,
    ) async {
      expect(AppSizes.settingsRowStackWidth, lessThan(800));
      await pumpRow(tester, AppSizes.settingsRowStackWidth - 80);
      final label = tester.getBottomLeft(find.text('Hint'));
      final control = tester.getTopLeft(find.text('Control'));
      expect(control.dy, greaterThanOrEqualTo(label.dy));
      // Stacked under the label, aligned to the row's own start padding.
      expect(control.dx, AppSpacing.lg);
      expect(tester.takeException(), isNull);
    });
  });

  group('SelectSetting', () {
    testWidgets('two exclusive options render as two visible segments', (
      tester,
    ) async {
      _prepare();
      var callbacks = 0;
      await tester.pumpWidget(
        _host(
          SelectSetting.preference(
            title: 'Display mode',
            preference: const ChoicePreference(_modeKey, 'detailed', [
              'detailed',
              'brief',
            ]),
            optionTranslation: const {'detailed': 'Detailed', 'brief': 'Brief'},
            onChanged: () => callbacks++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Select), findsNothing);
      expect(find.text('Detailed'), findsOneWidget);
      expect(find.text('Brief'), findsOneWidget);
      await tester.tap(find.text('Brief'));
      await tester.pump();
      await _flush(tester, appdata.saveData(false));
      expect(appdata.settings[_modeKey], 'brief');
      expect(callbacks, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('three short options render as three visible segments', (
      tester,
    ) async {
      _prepare();
      var callbacks = 0;
      await tester.pumpWidget(
        _host(
          SelectSetting.preference(
            title: 'Edge position',
            preference: const StringPreference(_threeKey, 'left'),
            optionTranslation: const {
              'left': 'Left',
              'bottom': 'Bottom',
              'right': 'Right',
            },
            onChanged: () => callbacks++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Select), findsNothing);
      for (final label in ['Left', 'Bottom', 'Right']) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('Right'));
      await tester.pump();
      await _flush(tester, appdata.saveData(false));
      expect(appdata.settings[_threeKey], 'right');
      expect(callbacks, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a long label falls back to the dropdown', (tester) async {
      _prepare();
      await tester.pumpWidget(
        _host(
          SelectSetting.preference(
            title: 'Startup',
            preference: const StringPreference(_threeKey, 'restore'),
            optionTranslation: const {
              'restore': 'Restore last tabs',
              'fresh': 'Open favorites',
              'remember': 'Remember',
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Select), findsOneWidget);
      expect(find.text('Remember'), findsNothing);
      await tester.tap(find.byType(Select));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FloatingMenuItem, 'Remember'));
      await tester.pump();
      await _flush(tester, appdata.saveData(false));
      expect(appdata.settings[_threeKey], 'remember');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a long label on two options keeps the dropdown', (
      tester,
    ) async {
      _prepare();
      await tester.pumpWidget(
        _host(
          SelectSetting.preference(
            title: 'Order',
            preference: const StringPreference(_threeKey, 'detailed'),
            optionTranslation: const {
              'detailed': 'Detailed first',
              'brief': 'Brief',
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Select), findsOneWidget);
      expect(find.text('Brief'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('four options keep the dropdown', (tester) async {
      _prepare();
      await tester.pumpWidget(
        _host(
          SelectSetting.preference(
            title: 'Search target',
            preference: const StringPreference(_targetKey, 'a'),
            optionTranslation: const {
              'a': 'Alpha',
              'b': 'Beta',
              'c': 'Gamma',
              'd': 'Delta',
            },
            help: 'Pick where search starts.',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.help_outline), findsOneWidget);
      expect(find.byType(Select), findsOneWidget);
      await tester.tap(find.byType(Select));
      await tester.pumpAndSettle();
      for (final label in ['Alpha', 'Beta', 'Gamma', 'Delta']) {
        expect(find.widgetWithText(FloatingMenuItem, label), findsOneWidget);
      }
      await tester.tap(find.widgetWithText(FloatingMenuItem, 'Beta'));
      await tester.pump();
      await _flush(tester, appdata.saveData(false));
      expect(appdata.settings[_targetKey], 'b');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('SwitchSetting', () {
    testWidgets('toggles from the row and once from the switch itself', (
      tester,
    ) async {
      _prepare();
      var callbacks = 0;
      await tester.pumpWidget(
        _host(
          SwitchSetting.reader(
            title: 'Page number',
            preference: ReaderPreferences.showPageNumberInReader,
            onChanged: () => callbacks++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      // Whole-row tap: anywhere on the label column flips the value.
      await tester.tap(find.text('Page number'));
      await tester.pump();
      await _flush(tester, appdata.saveData(false));
      expect(appdata.settings[_switchKey], isTrue);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      expect(callbacks, 1);
      // Tapping the switch must not toggle a second time through the row.
      await tester.tap(find.byType(Switch));
      await tester.pump();
      await _flush(tester, appdata.saveData(false));
      expect(appdata.settings[_switchKey], isFalse);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(callbacks, 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('keeps subtitle and the saving indicator', (tester) async {
      _prepare();
      await tester.pumpWidget(
        _host(
          SwitchSetting.reader(
            title: 'Page number',
            subtitle: 'Shows pages in the current chapter.',
            preference: ReaderPreferences.showPageNumberInReader,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Shows pages in the current chapter.'), findsOneWidget);
      final release = Completer<void>();
      final admission = AppDataOperations.instance.run(() => release.future);
      await tester.tap(find.byType(Switch));
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(SettingRow),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(find.byType(Switch), findsNothing);
      release.complete();
      await _flush(tester, Future.wait([admission, appdata.saveData(false)]));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
