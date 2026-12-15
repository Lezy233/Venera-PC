import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/features/comic_source/source_author_rules.dart';
import 'package:venera_next/features/settings/author_blacklist.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';

Directory _prepare() {
  final root = Directory.systemTemp.createTempSync('author-blacklist-');
  final previousPath = App.dataPath;
  final previous = jsonDecode(jsonEncode(appdata.toJson()['settings'])) as Map;
  App.dataPath = root.path;
  appdata.settings[AuthorPreferences.titleBlacklist.key] = <String>[];
  addTearDown(() {
    App.dataPath = previousPath;
    previous.forEach((key, value) => appdata.settings[key] = value);
    root.deleteSync(recursive: true);
  });
  return root;
}

Future<void> _flushSettings(WidgetTester tester) async {
  var completed = false;
  final saved = appdata
      .runPersistenceMaintenance((_) async {})
      .whenComplete(() => completed = true);
  for (var i = 0; i < 500 && !completed; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(completed, isTrue);
  await saved;
  await tester.pumpAndSettle();
}

Map<String, dynamic> _saved(Directory root) =>
    (jsonDecode(File('${root.path}/appdata.json').readAsStringSync())
            as Map)['settings']
        as Map<String, dynamic>;

void main() {
  App.dataPath = Directory.systemTemp.path;
  testWidgets(
    'author blacklist settings manages normalized custom entries and persists',
    (tester) async {
      final root = _prepare();
      final key = AuthorPreferences.titleBlacklist.key;
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: AuthorBlacklistSettings())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Built-in'), findsOneWidget);
      expect(find.text('Custom'), findsOneWidget);
      expect(find.text('No custom entries'), findsOneWidget);
      expect(find.text('cg'), findsOneWidget);
      expect(find.byTooltip('Delete'), findsNothing);

      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '  Studio ABC ');
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pump();
      await _flushSettings(tester);
      expect(appdata.settings[key], ['studioabc']);
      expect(_saved(root)[key], ['studioabc']);
      expect(find.byTooltip('Delete'), findsOneWidget);
      expect(
        authorFromWnacgTitle('[Studio ABC][NEKOPARA After]'),
        'NEKOPARA After',
      );

      await tester.tap(find.byTooltip('Delete'));
      await tester.pump();
      await _flushSettings(tester);
      expect(appdata.settings[key], isEmpty);
      expect(
        authorFromWnacgTitle('[Studio ABC][NEKOPARA After]'),
        'Studio ABC',
      );
      expect(find.text('No custom entries'), findsOneWidget);

      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Studio ABC');
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pump();
      await _flushSettings(tester);
      expect(appdata.settings[key], ['studioabc']);

      await tester.tap(find.text('Restore defaults'));
      await tester.pump();
      await _flushSettings(tester);
      expect(appdata.settings[key], isEmpty);
      expect(find.text('No custom entries'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
