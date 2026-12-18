import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/features/settings/logs.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/log.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  late List<LogItem> logs;

  setUp(() {
    final previousPath = App.dataPath;
    final previousCache = App.cachePath;
    App.dataPath = App.cachePath = Directory.systemTemp
        .createTempSync('logs-page-')
        .path;
    final muted = Log.isMuted;
    logs = List<LogItem>.of(Log.logs);
    Log.clear();
    Log.info('List lifecycle', 'log content');
    addTearDown(() {
      Log.clear();
      logs.forEach(Log.logs.add);
      Log.isMuted = muted;
      Directory(App.dataPath).deleteSync(recursive: true);
      App.dataPath = previousPath;
      App.cachePath = previousCache;
    });
  });

  testWidgets('rebuilds reuse one scroll controller and dispose it on exit', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LogsPage()));
    await tester.pumpAndSettle();
    expect(find.text('log content'), findsOneWidget);

    ScrollController controller() =>
        tester.widget<ListView>(find.byType(ListView)).controller!;
    final first = controller();
    // A rebuild through the page's own state (the log-level filter) must not
    // leave a fresh controller behind on every build.
    await tester.tap(find.byIcon(Icons.filter_list_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();
    expect(identical(controller(), first), isTrue);
    expect(tester.takeException(), isNull);

    // Leaving the page disposes the controller the page owned.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(() => first.addListener(() {}), throwsFlutterError);
  });
}
