import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/button.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/settings/setting_components.dart';
import 'package:venera_next/features/settings/settings_panel.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/preferences.dart';

const _sliderKey = 'settingGroupTestScale';

/// Snapshots the settings touched by these tests and points appdata at a
/// throwaway data directory so real saves stay local.
void _prepare() {
  final root = Directory.systemTemp.createTempSync('setting-group-');
  final previousPath = App.dataPath;
  final previousCache = App.cachePath;
  App.dataPath = App.cachePath = root.path;
  final previous = jsonDecode(jsonEncode(appdata.toJson()['settings'])) as Map;
  appdata.settings[_sliderKey] = 1.0;
  appdata.settings['deviceSpecificSettings'] = <String, dynamic>{};
  appdata.settings['disableSyncFields'] = '';
  addTearDown(() {
    previous.forEach((key, value) => appdata.settings[key] = value);
    App.dataPath = previousPath;
    App.cachePath = previousCache;
    root.deleteSync(recursive: true);
  });
}

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void _useWindow(
  WidgetTester tester, {
  double width = 600,
  double height = 800,
}) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// The panel [SettingGroup] paints around its rows: a raised surface with
/// [AppRadius.lg] corners and a 1px content border.
Material _panel(WidgetTester tester, [Finder? of]) => tester.widget<Material>(
  find
      .descendant(
        of: of ?? find.byType(SettingGroup),
        matching: find.byType(Material),
      )
      .first,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  testWidgets('rows sit in one raised panel with hairline separators', (
    tester,
  ) async {
    _useWindow(tester);
    await tester.pumpWidget(
      _host(
        const SettingGroup(
          children: [
            SettingRow(title: 'First', control: Text('a')),
            SettingRow(title: 'Second', control: Text('b')),
            SettingRow(title: 'Third', control: Text('c')),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    final colors = Theme.of(tester.element(find.text('First'))).colorScheme;
    final panel = _panel(tester);
    expect(panel.color, colors.contentSurfaceRaised);
    final shape = panel.shape! as RoundedSuperellipseBorder;
    expect(shape.borderRadius, BorderRadius.circular(AppRadius.lg));
    expect(shape.side.width, AppSizes.hairline);
    expect(shape.side.color, colors.contentBorder);
    expect(shape.side.style, BorderStyle.solid);
    expect(panel.clipBehavior, Clip.antiAlias);

    // Every row but the first is separated from its neighbour by one hairline.
    final dividers = tester.widgetList<Divider>(find.byType(Divider)).toList();
    expect(dividers.length, 2);
    for (final divider in dividers) {
      expect(divider.height, AppSizes.hairline);
      expect(divider.thickness, AppSizes.hairline);
      expect(divider.color, colors.contentBorder);
    }
    // The separator sits between the rows instead of above the first one.
    final firstBottom = tester.getRect(find.text('First')).bottom;
    final divider = tester.getRect(find.byType(Divider).first);
    final secondTop = tester.getRect(find.text('Second')).top;
    expect(divider.top, greaterThanOrEqualTo(firstBottom));
    expect(divider.bottom, lessThanOrEqualTo(secondTop));
  });

  testWidgets('groups are AppSpacing.xl apart and keep the row width', (
    tester,
  ) async {
    _useWindow(tester);
    await tester.pumpWidget(
      _host(
        const Column(
          children: [
            SettingGroup(
              children: [SettingRow(title: 'Above', control: Text('a'))],
            ),
            SettingGroup(
              children: [SettingRow(title: 'Below', control: Text('b'))],
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    final panels = find.byWidgetPredicate(
      (widget) =>
          widget is Material &&
          widget.shape is RoundedSuperellipseBorder &&
          (widget.shape! as RoundedSuperellipseBorder).borderRadius ==
              BorderRadius.circular(AppRadius.lg),
    );
    expect(panels, findsNWidgets(2));
    final above = tester.getRect(panels.first);
    final below = tester.getRect(panels.last);
    // The gap between two touching panels is the group spacing.
    expect(below.top - above.bottom, AppSpacing.xl);
    // The panel spans the settings column and the row keeps its own padding.
    expect(above.width, 600);
    expect(tester.getTopLeft(find.text('Above')).dx, AppSpacing.lg);
  });

  group('migrated rows keep their behavior inside a group', () {
    testWidgets('SliderSetting shows the value above a full-width slider', (
      tester,
    ) async {
      _prepare();
      _useWindow(tester);
      await tester.pumpWidget(
        _host(
          SettingGroup(
            children: [
              SliderSetting.preference(
                title: 'Tile scale',
                preference: const NumericPreference(
                  _sliderKey,
                  1,
                  min: 0.5,
                  max: 2,
                  step: 0.25,
                ),
                valueFormatter: (value) => '${value.toStringAsFixed(2)}x',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The value is readable next to the label, at the row's trailing edge.
      expect(find.text('1.00x'), findsOneWidget);
      expect(tester.getRect(find.text('1.00x')).right, 600 - AppSpacing.lg);
      // The slider spends a full-width line below the label instead of being
      // squeezed into the fixed control column.
      final slider = tester.getRect(find.byType(Slider));
      final label = tester.getRect(find.text('Tile scale'));
      expect(slider.top, greaterThanOrEqualTo(label.bottom));
      expect(slider.width, greaterThan(AppSizes.settingsControlColumnWidth));
      expect(slider.left, greaterThanOrEqualTo(AppSpacing.lg));
      expect(slider.right, lessThanOrEqualTo(600 - AppSpacing.lg));
      // One SettingRow row, no bare ListTile.
      expect(find.byType(ListTile), findsNothing);
      expect(find.byType(SettingRow), findsOneWidget);

      tester.widget<Slider>(find.byType(Slider)).onChanged!(1.25);
      await tester.pump();
      expect(appdata.settings[_sliderKey], 1.25);
      expect(find.text('1.25x'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('CallbackSetting keeps its action button and row tap', (
      tester,
    ) async {
      _useWindow(tester);
      var calls = 0;
      await tester.pumpWidget(
        _host(
          SettingGroup(
            children: [
              CallbackSetting(
                title: 'Delete cache',
                subtitle: 'Frees disk space',
                actionTitle: 'Clear',
                callback: () => calls++,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ListTile), findsNothing);
      expect(find.text('Frees disk space'), findsOneWidget);
      // The button hugs the trailing edge of the control column.
      expect(tester.getRect(find.byType(Button)).right, 600 - AppSpacing.lg);
      // The button and the whole-row tap each fire the callback once.
      await tester.tap(find.text('Clear'));
      await tester.pump();
      expect(calls, 1);
      await tester.tap(find.text('Delete cache'));
      await tester.pump();
      expect(calls, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PopupWindowSetting opens its panel from the whole row', (
      tester,
    ) async {
      _useWindow(tester);
      await tester.pumpWidget(
        _host(
          SettingGroup(
            children: [
              PopupWindowSetting(
                title: 'Explore Pages',
                builder: () => const Text('Panel content'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ListTile), findsNothing);
      // The trailing affordance sits in the right-aligned control column.
      expect(
        tester.getRect(find.byIcon(Icons.arrow_right)).right,
        600 - AppSpacing.lg,
      );
      await tester.tap(find.text('Explore Pages'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPanel), findsOneWidget);
      expect(find.text('Panel content'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
