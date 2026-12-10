import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/select.dart';
import 'package:venera_next/features/settings/reader.dart';
import 'package:venera_next/features/settings/reader_mode.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/reader_preference_store.dart';
import 'package:venera_next/foundation/reader_preferences.dart';
import 'package:venera_next/foundation/reader_presets.dart';

Future<void> _drain(WidgetTester tester) async {
  await tester.pump();
  var done = false;
  Object? failure;
  appdata
      .saveData(false)
      .then(
        (_) => done = true,
        onError: (Object error) {
          failure = error;
          done = true;
        },
      );
  for (var i = 0; i < 500 && !done; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(done, isTrue);
  expect(failure, isNull);
  await tester.pumpAndSettle();
}

Finder get _skipFirstPageSelect => find.descendant(
  of: find.widgetWithText(ListTile, 'Skip first page'),
  matching: find.byType(Select),
);

Future<void> _chooseYes(WidgetTester tester) async {
  await tester.ensureVisible(_skipFirstPageSelect);
  await tester.tap(_skipFirstPageSelect);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Yes').last);
  await _drain(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  App.dataPath = App.cachePath = Directory.systemTemp.path;
  late Directory root;
  late Map previous;
  late String oldPath;
  late String oldCachePath;

  setUp(() {
    oldPath = App.dataPath;
    oldCachePath = App.cachePath;
    previous = jsonDecode(jsonEncode(appdata.toJson()['settings'])) as Map;
    root = Directory.systemTemp.createTempSync('first-page-repro-');
    App.dataPath = App.cachePath = root.path;
    appdata.settings.resetGlobalReaderSettings();
    appdata.settings['readerScreenPicNumberForPortrait'] = 2;
    appdata.settings['readerScreenPicNumberForLandscape'] = 2;
    appdata.settings['readerModePresets'] = <dynamic>[];
    appdata.settings['readerPresetSelections'] = <String, dynamic>{};
    appdata.settings['readerPresetBindings'] = <String, dynamic>{};
    appdata.settings['deviceSpecificSettings'] = <String, dynamic>{};
    appdata.settings['comicSpecificSettings'] = <String, dynamic>{};
    appdata.settings['deviceId'] = 'first-page-test';
    appdata.settings['disableSyncFields'] = '';
  });

  tearDown(() {
    previous.forEach((key, value) => appdata.settings[key] = value);
    App.dataPath = oldPath;
    App.cachePath = oldCachePath;
    root.deleteSync(recursive: true);
  });

  Future<void> pumpSettings(
    WidgetTester tester, {
    String? comicId,
    ReaderPreferenceScope scope = ReaderPreferenceScope.global,
  }) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReaderModeSettings(
            comicId: comicId,
            sourceKey: comicId == null ? null : 'local',
            scope: scope,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_skipFirstPageSelect, findsOneWidget);
    expect(tester.widget<Select>(_skipFirstPageSelect).current, 'No');
  }

  testWidgets('repro: no preset writes and displays Yes in global scope', (
    tester,
  ) async {
    await pumpSettings(tester);
    await _chooseYes(tester);
    expect(
      <String, Object?>{
        'display': tester.widget<Select>(_skipFirstPageSelect).current,
        'raw': appdata.settings['showSingleImageOnFirstPage'],
        'resolved': ReaderPreferenceStore(
          settings: appdata.settings,
        ).read(ReaderPreferences.showSingleImageOnFirstPage),
      },
      <String, Object?>{'display': 'Yes', 'raw': true, 'resolved': true},
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('repro: selected preset writes and displays Yes', (tester) async {
    final preset = await tester.runAsync(
      () => const ReaderPresetStore().createFromCurrent('Double page'),
    );
    await tester.runAsync(
      () => const ReaderPresetStore().apply(
        preset!.id,
        ReaderPreferenceScope.global,
      ),
    );
    await pumpSettings(tester);
    await _chooseYes(tester);
    expect(
      <String, Object?>{
        'display': tester.widget<Select>(_skipFirstPageSelect).current,
        'raw': const ReaderPresetStore()
            .list
            .single
            .values['showSingleImageOnFirstPage'],
        'resolved': ReaderPreferenceStore(
          settings: appdata.settings,
        ).read(ReaderPreferences.showSingleImageOnFirstPage),
        'preset': const ReaderPresetStore().selectedId,
      },
      <String, Object?>{
        'display': 'Yes',
        'raw': true,
        'resolved': true,
        'preset': preset!.id,
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('repro: narrow full settings host writes and displays Yes', (
    tester,
  ) async {
    appdata.settings['readerMode'] = 'galleryRightToLeft';
    tester.view.physicalSize = const Size(375, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ReaderSettings())),
    );
    await tester.pumpAndSettle();
    await _chooseYes(tester);
    expect(tester.widget<Select>(_skipFirstPageSelect).current, 'Yes');
    expect(appdata.settings['showSingleImageOnFirstPage'], isTrue);
    expect(
      ReaderPreferenceStore(
        settings: appdata.settings,
      ).read(ReaderPreferences.showSingleImageOnFirstPage),
      isTrue,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('repro: comic scope writes and displays Yes', (tester) async {
    await pumpSettings(
      tester,
      comicId: 'book',
      scope: ReaderPreferenceScope.comic,
    );
    await _chooseYes(tester);
    expect(
      <String, Object?>{
        'display': tester.widget<Select>(_skipFirstPageSelect).current,
        'raw': appdata
            .settings['comicSpecificSettings']['book@local']['showSingleImageOnFirstPage'],
        'resolved': ReaderPreferenceStore(
          settings: appdata.settings,
          scope: ReaderPreferenceScope.comic,
          comicId: 'book',
          sourceKey: 'local',
        ).read(ReaderPreferences.showSingleImageOnFirstPage),
      },
      <String, Object?>{'display': 'Yes', 'raw': true, 'resolved': true},
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
