import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/message.dart';

/// Mirrors the production mount point: [OverlayWidget] sits above the
/// Navigator inside `MaterialApp.builder`, so its state is reachable from both
/// page and dialog contexts.
Widget _app(Widget home) {
  return MaterialApp(
    builder: (context, child) =>
        OverlayWidget(child ?? const SizedBox.shrink()),
    home: home,
  );
}

void main() {
  testWidgets('toast is hosted by the root overlay, outside the page route', (
    tester,
  ) async {
    late BuildContext pageContext;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) {
              pageContext = context;
              return const Text('page body');
            },
          ),
        ),
      ),
    );

    showToast(message: 'Layer toast', context: pageContext);
    await tester.pump();

    final toast = find.text('Layer toast');
    expect(toast, findsOneWidget);

    final rootOverlay = Navigator.of(pageContext, rootNavigator: true).overlay;
    final hostOverlay = find
        .ancestor(of: toast, matching: find.byType(Overlay))
        .first;
    expect(tester.state<OverlayState>(hostOverlay), same(rootOverlay));

    // The toast must not be painted inside the page's route subtree.
    expect(
      find.ancestor(of: toast, matching: find.byType(Scaffold)),
      findsNothing,
    );

    // Note: the root Overlay is owned by the Navigator, so the root Navigator
    // itself is always one ancestor. More than one would mean the toast ended
    // up inside a nested/route navigator, which is what this test guards.
    expect(
      find.ancestor(of: toast, matching: find.byType(Navigator)),
      findsOneWidget,
    );
  });

  testWidgets('toast rect stays inside the viewport on a narrow window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(500, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext pageContext;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) {
              pageContext = context;
              return const Text('page body');
            },
          ),
        ),
      ),
    );

    showToast(message: 'Viewport toast', context: pageContext);
    await tester.pump();

    final rect = tester.getRect(find.text('Viewport toast'));
    const viewport = Rect.fromLTWH(0, 0, 500, 700);
    expect(rect.left, greaterThanOrEqualTo(viewport.left));
    expect(rect.right, lessThanOrEqualTo(viewport.right));
    expect(rect.top, greaterThanOrEqualTo(viewport.top));
    expect(rect.bottom, lessThanOrEqualTo(viewport.bottom));
  });

  testWidgets('toast from a page context is visible', (tester) async {
    late BuildContext pageContext;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) {
              pageContext = context;
              return const Text('page body');
            },
          ),
        ),
      ),
    );

    showToast(message: 'Page toast', context: pageContext);
    await tester.pump();

    expect(find.text('Page toast'), findsOneWidget);
  });

  testWidgets('toast from a showDialog context is visible', (tester) async {
    late BuildContext pageContext;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) {
              pageContext = context;
              return const Text('page body');
            },
          ),
        ),
      ),
    );

    late BuildContext dialogContext;
    showDialog<void>(
      context: pageContext,
      builder: (context) {
        dialogContext = context;
        return const AlertDialog(content: Text('dialog body'));
      },
    );
    await tester.pumpAndSettle();
    expect(find.text('dialog body'), findsOneWidget);

    showToast(message: 'Dialog toast', context: dialogContext);
    await tester.pump();

    expect(find.text('Dialog toast'), findsOneWidget);
    final rootOverlay = Navigator.of(pageContext, rootNavigator: true).overlay;
    final hostOverlay = find
        .ancestor(of: find.text('Dialog toast'), matching: find.byType(Overlay))
        .first;
    expect(tester.state<OverlayState>(hostOverlay), same(rootOverlay));
  });

  testWidgets('single toast disappears after two seconds', (tester) async {
    late BuildContext pageContext;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) {
              pageContext = context;
              return const Text('page body');
            },
          ),
        ),
      ),
    );

    showToast(message: 'Short toast', context: pageContext);
    await tester.pump();
    expect(find.text('Short toast'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Short toast'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Short toast'), findsNothing);
  });

  testWidgets('multiple toasts stack vertically in order and expire', (
    tester,
  ) async {
    late BuildContext pageContext;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) {
              pageContext = context;
              return const Text('page body');
            },
          ),
        ),
      ),
    );

    showToast(message: 'First toast', context: pageContext);
    showToast(message: 'Second toast', context: pageContext);
    await tester.pump();

    final firstRect = tester.getRect(find.text('First toast'));
    final secondRect = tester.getRect(find.text('Second toast'));
    expect(firstRect.overlaps(secondRect), isFalse);
    expect(firstRect.top, lessThan(secondRect.top));

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('First toast'), findsNothing);
    expect(find.text('Second toast'), findsNothing);
  });

  testWidgets('toast does not block taps on the widget below it', (
    tester,
  ) async {
    var taps = 0;
    late BuildContext pageContext;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) {
              pageContext = context;
              return Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 400,
                  height: 200,
                  child: ElevatedButton(
                    onPressed: () => taps++,
                    child: const Text('underlay button'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    showToast(message: 'Pointer toast', context: pageContext);
    await tester.pump();

    await tester.tapAt(tester.getCenter(find.text('Pointer toast')));
    await tester.pump();

    expect(taps, 1);
    expect(find.text('Pointer toast'), findsOneWidget);
  });

  testWidgets('pending toasts are released when the host unmounts', (
    tester,
  ) async {
    late BuildContext pageContext;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) {
              pageContext = context;
              return const Text('page body');
            },
          ),
        ),
      ),
    );

    showToast(message: 'Doomed toast', context: pageContext, seconds: 10);
    await tester.pump();
    expect(find.text('Doomed toast'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
    expect(find.text('Doomed toast'), findsNothing);
  });

  testWidgets('toast does not steal keyboard focus', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    late BuildContext pageContext;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) {
              pageContext = context;
              return TextField(controller: controller);
            },
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    final focusBefore = FocusManager.instance.primaryFocus;
    expect(focusBefore, isNotNull);

    showToast(message: 'Focus toast', context: pageContext);
    await tester.pump();

    expect(FocusManager.instance.primaryFocus, same(focusBefore));
    expect(focusBefore!.hasFocus, isTrue);
  });
}
