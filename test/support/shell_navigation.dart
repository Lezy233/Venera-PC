import 'package:flutter_test/flutter_test.dart';

/// Taps the back control the desktop workspace shell renders for its page
/// area (workspace top bar, or the vertical sidebar header when the tab strip
/// is on the side). Pages inside that shell no longer draw their own back
/// button. See `design-spec.md` §7.1.
Future<void> tapShellBack(WidgetTester tester) async {
  // The shell's back control lives in WindowFrame's merged title bar (or the
  // vertical tab sidebar header), outside the DesktopWorkspace subtree.
  final back = find.byTooltip('Back');
  expect(back, findsOneWidget);
  await tester.tap(back);
  await tester.pump();
}
