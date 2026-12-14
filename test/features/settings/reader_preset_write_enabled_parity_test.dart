import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/select.dart';
import 'package:venera_next/features/settings/reader_mode.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/preferences.dart';
import 'package:venera_next/foundation/reader_preference_store.dart';
import 'package:venera_next/foundation/reader_preferences.dart';
import 'package:venera_next/foundation/reader_presets.dart';

const _comicId = 'book';
const _sourceKey = 'local';
const _deviceId = 'preset-enabled-parity';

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
    root = Directory.systemTemp.createTempSync('preset-enabled-parity-');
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

  testWidgets(
    '_setPreference under selected comic preset writes and reads back',
    (tester) async {
      final target = jsonEncode(['comic', _sourceKey, _comicId]);
      appdata.settings['readerModePresets'] = [
        {
          'id': 'preset-1',
          'name': 'Preset',
          'values': {'showSingleImageOnFirstPage': false},
        },
      ];
      appdata.settings['readerPresetSelections'] = {target: 'preset-1'};
      appdata.settings['readerPresetBindings'] = {target: 'preset-1'};
      appdata.settings['comicSpecificSettings'] = {
        '$_comicId@$_sourceKey': {'enabled': false},
      };
      final store = ReaderPreferenceStore(
        settings: appdata.settings,
        scope: ReaderPreferenceScope.comic,
        comicId: _comicId,
        sourceKey: _sourceKey,
      );
      expect(store.read(ReaderPreferences.showSingleImageOnFirstPage), isFalse);

      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReaderModeSettings(
              comicId: _comicId,
              sourceKey: _sourceKey,
              scope: ReaderPreferenceScope.comic,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(_skipFirstPageSelect);
      await tester.tap(_skipFirstPageSelect);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yes').last);
      await _drain(tester);

      expect(
        const ReaderPresetStore(
          scope: ReaderPreferenceScope.comic,
          comicId: _comicId,
          sourceKey: _sourceKey,
        ).list.single.values['showSingleImageOnFirstPage'],
        isTrue,
      );
      expect(store.read(ReaderPreferences.showSingleImageOnFirstPage), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final (preference, value) in <(Preference<Object>, Object)>[
    (ReaderPreferences.reverseTapToTurnPages, true),
    (ReaderPreferences.enableDoubleTapToZoom, false),
    (ReaderPreferences.enablePageAnimation, false),
    (ReaderPreferences.showSingleImageOnFirstPage, true),
    (ReaderPreferences.readerSideMargin, 17),
    (ReaderPreferences.limitImageWidth, false),
  ]) {
    test(
      'selected comic preset writes and reads back ${preference.key}',
      () async {
        final target = jsonEncode(['comic', _sourceKey, _comicId]);
        appdata.settings['readerModePresets'] = [
          {
            'id': 'preset-1',
            'name': 'Preset',
            'values': {'readerSideMargin': 0},
          },
        ];
        appdata.settings['readerPresetSelections'] = {target: 'preset-1'};
        appdata.settings['readerPresetBindings'] = {target: 'preset-1'};
        appdata.settings['comicSpecificSettings'] = {
          '$_comicId@$_sourceKey': {'enabled': false},
        };
        final store = ReaderPreferenceStore(
          settings: appdata.settings,
          scope: ReaderPreferenceScope.comic,
          comicId: _comicId,
          sourceKey: _sourceKey,
        );
        await appdata.updateSettings((draft) {
          ReaderPreferenceStore(
            settings: draft,
            scope: ReaderPreferenceScope.comic,
            comicId: _comicId,
            sourceKey: _sourceKey,
          ).write(preference, value);
        });
        final expected = preference.normalize(value);
        expect(
          const ReaderPresetStore(
            scope: ReaderPreferenceScope.comic,
            comicId: _comicId,
            sourceKey: _sourceKey,
          ).list.single.values[preference.key],
          expected,
        );
        expect(
          appdata.settings.isComicSpecificSettingsEnabled(_comicId, _sourceKey),
          isTrue,
        );
        expect(store.read(preference), expected);
        expect(
          ReaderPreferenceStore(
            settings: appdata.settings,
            scope: ReaderPreferenceScope.global,
          ).read(preference),
          preference.normalize(null),
        );
      },
    );
  }
}
