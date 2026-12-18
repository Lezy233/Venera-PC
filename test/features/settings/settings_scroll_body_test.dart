import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/appbar.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/settings/setting_components.dart';

Widget _pane(double width, List<Widget> slivers) => MaterialApp(
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        height: 600,
        child: SettingsScrollBody(slivers: slivers),
      ),
    ),
  ),
);

List<Widget> _slivers() => [
  const SliverAppbar(title: Text('Appearance')),
  SliverToBoxAdapter(
    child: SizedBox(height: 2000, child: Text('Settings content')),
  ),
];

void main() {
  test('centers the capped content inside a pane of any width', () {
    expect(
      settingsContentHorizontalInset(AppSizes.settingsContentMaxWidth + 400),
      200,
    );
    expect(settingsContentHorizontalInset(AppSizes.settingsContentMaxWidth), 0);
    expect(settingsContentHorizontalInset(600), 0);
  });

  for (final (pane, content) in [(1200.0, 800.0), (600.0, 600.0)]) {
    testWidgets('viewport spans the pane at $pane while content is $content', (
      tester,
    ) async {
      tester.view.physicalSize = Size(pane + 100, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_pane(pane, _slivers()));
      await tester.pump();
      // The scroll view (and so its scrollbar) belongs to the pane viewport.
      expect(tester.getSize(find.byType(CustomScrollView)).width, pane);
      // Only the content is centered and capped at the design width.
      final contentRect = tester.getRect(find.text('Settings content'));
      expect(contentRect.left, (pane - content) / 2);
      expect(contentRect.right, (pane + content) / 2);
      // The pinned header rides along inside the same content column.
      expect(find.text('Appearance'), findsOneWidget);
      expect(tester.getRect(find.text('Appearance')).left, greaterThan(0));
      expect(tester.takeException(), isNull);
    });
  }
}
