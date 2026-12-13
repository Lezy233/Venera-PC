import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/select.dart';
import 'package:venera_next/features/reader/page_layout.dart';
import 'package:venera_next/features/settings/reader_mode.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/reader_preference_store.dart';
import 'package:venera_next/foundation/reader_preferences.dart';
import 'package:venera_next/foundation/reader_presets.dart';

const _preference = ReaderPreferences.showSingleImageOnFirstPage;
const _deviceId = 'skip-first-page-matrix';
const _comicId = 'book';
const _sourceKey = 'local';

/// Waits for the real persistence queue behind a menu selection.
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

String? _displayed(WidgetTester tester) =>
    tester.widget<Select>(_skipFirstPageSelect).current;

/// Opens the real dropdown and taps a real menu entry.
Future<void> _choose(WidgetTester tester, String label) async {
  await tester.ensureVisible(_skipFirstPageSelect);
  await tester.tap(_skipFirstPageSelect);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await _drain(tester);
}

/// Raw persisted settings, without any preset/scope resolution.
Map<String, dynamic> get _stored =>
    appdata.toJson()['settings'] as Map<String, dynamic>;

Object? _deviceStored(String key) =>
    ((_stored['deviceSpecificSettings'] as Map)[_deviceId] as Map)[key];

Object? _comicStored(String key, [String comicId = _comicId]) =>
    ((_stored['comicSpecificSettings'] as Map)['$comicId@$_sourceKey']
        as Map)[key];

bool _resolved(
  ReaderPreferenceScope scope, {
  String? comicId,
  String? sourceKey,
}) => ReaderPreferenceStore(
  settings: appdata.settings,
  scope: scope,
  comicId: comicId,
  sourceKey: sourceKey,
).read(_preference);

/// Mirrors the reader's own portrait layout resolution.
ReaderPageLayout _readerLayout() {
  final settings = appdata.settings.readerSettings(_comicId, _sourceKey);
  return ReaderPageLayout(
    imagesPerPage: settings.readerScreenPicNumberForPortrait,
    singleImageOnFirstPage: settings.showSingleImageOnFirstPage,
  );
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
    root = Directory.systemTemp.createTempSync('skip-first-page-matrix-');
    App.dataPath = App.cachePath = root.path;
    appdata.settings.resetGlobalReaderSettings();
    appdata.settings['readerScreenPicNumberForPortrait'] = 2;
    appdata.settings['readerScreenPicNumberForLandscape'] = 2;
    appdata.settings['readerModePresets'] = <dynamic>[];
    appdata.settings['readerPresetSelections'] = <String, dynamic>{};
    appdata.settings['readerPresetBindings'] = <String, dynamic>{};
    appdata.settings['deviceSpecificSettings'] = <String, dynamic>{};
    appdata.settings['comicSpecificSettings'] = <String, dynamic>{};
    appdata.settings['deviceId'] = _deviceId;
    appdata.settings['disableSyncFields'] = '';
  });

  tearDown(() {
    previous.forEach((key, value) => appdata.settings[key as String] = value);
    App.dataPath = oldPath;
    App.cachePath = oldCachePath;
    root.deleteSync(recursive: true);
  });

  Future<void> pumpSettings(
    WidgetTester tester, {
    String? comicId,
    ReaderPreferenceScope scope = ReaderPreferenceScope.global,
    String? expected = 'No',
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
            sourceKey: comicId == null ? null : _sourceKey,
            scope: scope,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_skipFirstPageSelect, findsOneWidget);
    expect(_displayed(tester), expected);
  }

  testWidgets(
    '3.1 real control selects Yes then No and echoes the written layer',
    (tester) async {
      await pumpSettings(tester);
      await _choose(tester, 'Yes');
      expect(
        <String, Object?>{
          'display': _displayed(tester),
          'global': _stored[_preference.key],
          'resolved': _resolved(ReaderPreferenceScope.global),
        },
        <String, Object?>{'display': 'Yes', 'global': true, 'resolved': true},
      );
      await _choose(tester, 'No');
      expect(
        <String, Object?>{
          'display': _displayed(tester),
          'global': _stored[_preference.key],
          'resolved': _resolved(ReaderPreferenceScope.global),
        },
        <String, Object?>{'display': 'No', 'global': false, 'resolved': false},
      );
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '3.2 global layer round trip writes and reads back only the default layer',
    (tester) async {
      await pumpSettings(tester);
      await _choose(tester, 'Yes');
      expect(
        <String, Object?>{
          'global': _stored[_preference.key],
          'resolved': _resolved(ReaderPreferenceScope.global),
          'deviceRecords': (_stored['deviceSpecificSettings'] as Map).length,
          'comicRecords': (_stored['comicSpecificSettings'] as Map).length,
        },
        <String, Object?>{
          'global': true,
          'resolved': true,
          'deviceRecords': 0,
          'comicRecords': 0,
        },
      );
      await _choose(tester, 'No');
      expect(
        <String, Object?>{
          'global': _stored[_preference.key],
          'resolved': _resolved(ReaderPreferenceScope.global),
          'deviceRecords': (_stored['deviceSpecificSettings'] as Map).length,
          'comicRecords': (_stored['comicSpecificSettings'] as Map).length,
        },
        <String, Object?>{
          'global': false,
          'resolved': false,
          'deviceRecords': 0,
          'comicRecords': 0,
        },
      );
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '3.2 device layer round trip writes and reads back only this device',
    (tester) async {
      await pumpSettings(tester, scope: ReaderPreferenceScope.device);
      await _choose(tester, 'Yes');
      expect(
        <String, Object?>{
          'display': _displayed(tester),
          'device': _deviceStored(_preference.key),
          'deviceEnabled': _deviceStored('enabled'),
          'global': _stored[_preference.key],
          'resolved': _resolved(ReaderPreferenceScope.device),
        },
        <String, Object?>{
          'display': 'Yes',
          'device': true,
          'deviceEnabled': true,
          'global': false,
          'resolved': true,
        },
      );
      await _choose(tester, 'No');
      expect(
        <String, Object?>{
          'display': _displayed(tester),
          'device': _deviceStored(_preference.key),
          'deviceEnabled': _deviceStored('enabled'),
          'global': _stored[_preference.key],
          'resolved': _resolved(ReaderPreferenceScope.device),
        },
        <String, Object?>{
          'display': 'No',
          'device': false,
          'deviceEnabled': true,
          'global': false,
          'resolved': false,
        },
      );
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '3.2 comic layer round trip writes and reads back only this comic',
    (tester) async {
      await pumpSettings(
        tester,
        comicId: _comicId,
        scope: ReaderPreferenceScope.comic,
      );
      await _choose(tester, 'Yes');
      expect(
        <String, Object?>{
          'display': _displayed(tester),
          'comic': _comicStored(_preference.key),
          'comicEnabled': _comicStored('enabled'),
          'global': _stored[_preference.key],
          'resolved': _resolved(
            ReaderPreferenceScope.comic,
            comicId: _comicId,
            sourceKey: _sourceKey,
          ),
          'otherComic': _resolved(
            ReaderPreferenceScope.comic,
            comicId: 'other',
            sourceKey: _sourceKey,
          ),
          'records': (_stored['comicSpecificSettings'] as Map).keys.toList(),
        },
        <String, Object?>{
          'display': 'Yes',
          'comic': true,
          'comicEnabled': true,
          'global': false,
          'resolved': true,
          'otherComic': false,
          'records': ['book@local'],
        },
      );
      await _choose(tester, 'No');
      expect(
        <String, Object?>{
          'display': _displayed(tester),
          'comic': _comicStored(_preference.key),
          'comicEnabled': _comicStored('enabled'),
          'global': _stored[_preference.key],
          'resolved': _resolved(
            ReaderPreferenceScope.comic,
            comicId: _comicId,
            sourceKey: _sourceKey,
          ),
          'otherComic': _resolved(
            ReaderPreferenceScope.comic,
            comicId: 'other',
            sourceKey: _sourceKey,
          ),
          'records': (_stored['comicSpecificSettings'] as Map).keys.toList(),
        },
        <String, Object?>{
          'display': 'No',
          'comic': false,
          'comicEnabled': true,
          'global': false,
          'resolved': false,
          'otherComic': false,
          'records': ['book@local'],
        },
      );
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '3.2 selected preset receives the edit and keeps it after re-apply',
    (tester) async {
      final preset = (await tester.runAsync(
        () => const ReaderPresetStore().createFromCurrent('Double page'),
      ))!;
      await tester.runAsync(
        () => const ReaderPresetStore().apply(
          preset.id,
          ReaderPreferenceScope.global,
        ),
      );
      await pumpSettings(tester);

      final before = const ReaderPresetStore().list.single.values;
      await _choose(tester, 'Yes');
      final edited = const ReaderPresetStore().list.single.values;
      expect(edited[_preference.key], isTrue);
      expect(
        {
          for (final entry in edited.entries)
            if (entry.key != _preference.key) entry.key: entry.value,
        },
        {
          for (final entry in before.entries)
            if (entry.key != _preference.key) entry.key: entry.value,
        },
      );
      expect(
        <String, Object?>{
          'id': const ReaderPresetStore().selectedId,
          'resolved': _resolved(ReaderPreferenceScope.global),
          'display': _displayed(tester),
        },
        <String, Object?>{'id': preset.id, 'resolved': true, 'display': 'Yes'},
      );

      // Re-applying the same preset must keep the chosen value.
      await tester.runAsync(
        () => const ReaderPresetStore().apply(
          preset.id,
          ReaderPreferenceScope.global,
        ),
      );
      await _drain(tester);
      expect(
        <String, Object?>{
          'id': const ReaderPresetStore().selectedId,
          'preset':
              const ReaderPresetStore().list.single.values[_preference.key],
          'global': _stored[_preference.key],
          'resolved': _resolved(ReaderPreferenceScope.global),
          'display': _displayed(tester),
        },
        <String, Object?>{
          'id': preset.id,
          'preset': true,
          'global': true,
          'resolved': true,
          'display': 'Yes',
        },
      );
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('3.3 chosen value survives page re-entry and a settings reload', (
    tester,
  ) async {
    await pumpSettings(tester);
    await _choose(tester, 'Yes');
    await tester.pumpWidget(const SizedBox.shrink());

    // Re-entering the page keeps the chosen value.
    await pumpSettings(tester, expected: 'Yes');

    // Restart equivalence: the persisted file is re-read into the settings.
    final disk =
        jsonDecode(File('${root.path}/appdata.json').readAsStringSync()) as Map;
    expect((disk['settings'] as Map)[_preference.key], isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    appdata.settings[_preference.key] = false;
    expect(_stored[_preference.key], isFalse);
    await tester.runAsync(() => appdata.loadDataForTesting(root.path));
    await tester.pumpAndSettle();
    expect(_stored[_preference.key], isTrue);
    expect(_resolved(ReaderPreferenceScope.global), isTrue);

    await pumpSettings(tester, expected: 'Yes');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '3.4 choosing Yes changes the reader page count and first page range',
    (tester) async {
      await pumpSettings(tester);
      final paired = _readerLayout();
      expect(paired.imagesPerPage, 2);
      expect(paired.singleImageOnFirstPage, isFalse);
      expect(paired.pageCount(6), 3);
      expect(paired.imageRange(1, 6), (0, 2));

      await _choose(tester, 'Yes');
      final cover = _readerLayout();
      expect(cover.singleImageOnFirstPage, isTrue);
      expect(cover.pageCount(6), 4);
      expect(cover.imageRange(1, 6), (0, 1));
      expect(cover.firstImageOnPage(2), 2);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '3.4 choosing No restores the paired page count and first page range',
    (tester) async {
      appdata.settings[_preference.key] = true;
      await pumpSettings(tester, expected: 'Yes');
      expect(_readerLayout().pageCount(6), 4);
      expect(_readerLayout().imageRange(1, 6), (0, 1));

      await _choose(tester, 'No');
      final paired = _readerLayout();
      expect(paired.singleImageOnFirstPage, isFalse);
      expect(paired.pageCount(6), 3);
      expect(paired.imageRange(1, 6), (0, 2));
      expect(paired.firstImageOnPage(2), 3);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
