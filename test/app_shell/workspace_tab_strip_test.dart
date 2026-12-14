import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import 'package:venera_next/routing/app_navigation.dart';

WorkspaceTabRecord _tab(String title) => WorkspaceTabRecord(
  routes: [
    WorkspaceRouteRecord(
      kind: WorkspacePageKind.home,
      arguments: {'title': title},
    ),
  ],
);

Future<void> _secondaryTap(WidgetTester tester, Finder finder) => tester.tap(
  finder,
  buttons: kSecondaryMouseButton,
  kind: PointerDeviceKind.mouse,
);

void main() {
  setUp(() => workspaceTabDragActive.value = false);

  Future<WorkspaceRecord> pumpStrip(
    WidgetTester tester,
    List<String> titles,
  ) async {
    final tabs = [for (final title in titles) _tab(title)];
    final record = WorkspaceRecord(
      directory: '/isolated',
      tabs: tabs,
      activeId: tabs[1].id,
      recent: [tabs[1].id],
    );
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: appNavigation.rootNavigatorKey,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => WorkspaceTabStrip(
              record: record,
              activate: (_) {},
              close: (_) {},
              newTab: () {},
              visited: {for (final tab in tabs) tab.id},
              reorder: (oldIndex, newIndex) =>
                  setState(() => record.reorder(oldIndex, newIndex)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return record;
  }

  Finder tabFor(WorkspaceRecord record, int index) =>
      find.byKey(ValueKey(record.tabs[index].id));

  PopupMenuItem menuItem(WidgetTester tester, String label) =>
      tester.widget<PopupMenuItem>(
        find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
        ),
      );

  List<String> order(WorkspaceRecord record) => [
    for (final tab in record.tabs) tab.current.arguments['title'] as String,
  ];

  testWidgets(
    'menu disables endpoints and reorders through the drag callback',
    (tester) async {
      final record = await pumpStrip(tester, ['One', 'Two', 'Three']);
      final activeId = record.activeId;

      await _secondaryTap(tester, tabFor(record, 0));
      await tester.pumpAndSettle();

      expect(menuItem(tester, 'Move left').enabled, isFalse);
      expect(menuItem(tester, 'Move right').enabled, isTrue);
      expect(workspaceTabDragActive.value, isFalse);

      await tester.tap(find.text('Move right'));
      await tester.pumpAndSettle();
      expect(order(record), ['Two', 'One', 'Three']);
      expect(record.activeId, activeId);
      expect(record.active!.current.arguments['title'] as String, 'Two');
      expect(workspaceTabDragActive.value, isFalse);
    },
  );

  testWidgets('last tab can only move left', (tester) async {
    final record = await pumpStrip(tester, ['One', 'Two', 'Three']);
    final activeId = record.activeId;

    await _secondaryTap(tester, tabFor(record, 2));
    await tester.pumpAndSettle();

    expect(menuItem(tester, 'Move left').enabled, isTrue);
    expect(menuItem(tester, 'Move right').enabled, isFalse);

    await tester.tap(find.text('Move left'));
    await tester.pumpAndSettle();
    expect(order(record), ['One', 'Three', 'Two']);
    expect(record.activeId, activeId);
    expect(workspaceTabDragActive.value, isFalse);
  });

  testWidgets('right-click does not activate the tab or start a drag', (
    tester,
  ) async {
    final record = await pumpStrip(tester, ['One', 'Two', 'Three']);
    final activeId = record.activeId;

    await _secondaryTap(tester, tabFor(record, 0));
    await tester.pumpAndSettle();
    expect(find.text('Move left'), findsOneWidget);
    expect(record.activeId, activeId);
    expect(workspaceTabDragActive.value, isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Move left'), findsNothing);
    expect(order(record), ['One', 'Two', 'Three']);
    expect(workspaceTabDragActive.value, isFalse);
  });

  Future<void> dragTab(
    WidgetTester tester,
    WorkspaceRecord record,
    int index,
    double dx,
  ) async {
    final gesture = await tester.startGesture(
      tester.getCenter(tabFor(record, index)),
    );
    await tester.pump();
    expect(workspaceTabDragActive.value, isTrue);
    const steps = 10;
    for (var step = 0; step < steps; step++) {
      await gesture.moveBy(Offset(dx / steps, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(workspaceTabDragActive.value, isFalse);
  }

  testWidgets('drag right swaps adjacent tabs and keeps the active tab', (
    tester,
  ) async {
    final record = await pumpStrip(tester, ['One', 'Two', 'Three']);
    final activeId = record.activeId;

    await dragTab(tester, record, 0, 240);
    expect(order(record), ['Two', 'One', 'Three']);
    expect(record.activeId, activeId);
  });

  testWidgets('drag left swaps adjacent tabs and keeps the active tab', (
    tester,
  ) async {
    final record = await pumpStrip(tester, ['One', 'Two', 'Three']);
    final activeId = record.activeId;

    await dragTab(tester, record, 2, -240);
    expect(order(record), ['One', 'Three', 'Two']);
    expect(record.activeId, activeId);
  });

  testWidgets('drag across multiple tabs lands at the final position', (
    tester,
  ) async {
    final record = await pumpStrip(tester, ['One', 'Two', 'Three']);
    final activeId = record.activeId;

    await dragTab(tester, record, 0, 600);
    expect(order(record), ['Two', 'Three', 'One']);
    expect(record.activeId, activeId);
  });
}
