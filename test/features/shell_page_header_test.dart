import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/foundation/appdata.dart';

/// History and local comics are auxiliary pages: they are pushed into a
/// workspace tab without a [WorkspacePageScope] of their own, so only the
/// tab's chrome scope tells them the shell already owns page back.
/// See `design-spec.md` §7.1.
class _EmptyHistory extends HistoryManager {
  _EmptyHistory() : super.create();

  @override
  List<History> getAll() => const [];
}

void main() {
  late _EmptyHistory manager;

  setUp(() {
    manager = _EmptyHistory();
    appdata.settings['language'] = 'en-US';
    addTearDown(manager.dispose);
  });

  Future<void> pumpHeader(WidgetTester tester, {required bool inShell}) async {
    final chrome = DesktopChromeController();
    addTearDown(chrome.dispose);
    await tester.pumpWidget(
      DesktopChromeScope(
        controller: chrome,
        providesPageBack: inShell,
        child: MaterialApp(
          home: HistoryScope(
            manager: manager,
            child: HistoryPage(manager: manager),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('history header keeps no back inside the workspace shell', (
    tester,
  ) async {
    await pumpHeader(tester, inShell: true);
    expect(find.text('History'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    expect(find.byTooltip('Back'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history header keeps its back outside the shell', (
    tester,
  ) async {
    await pumpHeader(tester, inShell: false);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
