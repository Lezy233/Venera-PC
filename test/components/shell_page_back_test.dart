import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/appbar.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/workspace_page_scope.dart';
import 'package:venera_next/foundation/workspace_record.dart';

/// The desktop workspace wraps a tab's page area in a chrome scope that owns
/// page back, and tracked pages additionally carry a [WorkspacePageScope].
/// A modal or single-column page inherits only the shell's root chrome, which
/// does not own page back. See `design-spec.md` §7.1.
class _Host {
  _Host({required this.providesPageBack, this.tracked = false});

  final bool providesPageBack;

  /// Only tracked workspace pages own a [WorkspacePageScope]; auxiliary pages
  /// such as history and local comics do not.
  final bool tracked;

  late final DesktopChromeController chrome = DesktopChromeController();
  late final WorkspacePageBinding binding = WorkspacePageBinding(
    WorkspaceRouteRecord(kind: WorkspacePageKind.home),
    () {},
  );

  /// The scopes sit above the navigator, exactly as the shell mounts them:
  /// every route the navigator builds inherits them.
  Widget wrap(Widget child) {
    Widget scoped = DesktopChromeScope(
      controller: chrome,
      providesPageBack: providesPageBack,
      child: MaterialApp(home: child),
    );
    if (tracked) {
      scoped = WorkspacePageScope(binding: binding, child: scoped);
    }
    return scoped;
  }

  void dispose() {
    chrome.dispose();
    binding.dispose();
  }
}

class _SliverPage extends StatelessWidget {
  const _SliverPage();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: CustomScrollView(slivers: [SliverAppbar(title: Text('Detail'))]),
  );
}

Future<void> _pushSliverPage(WidgetTester tester, _Host host) async {
  await tester.pumpWidget(
    host.wrap(
      Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () =>
                Navigator.of(tester.element(find.byType(TextButton))).push(
                  MaterialPageRoute<void>(builder: (_) => const _SliverPage()),
                ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  for (final tracked in [false, true]) {
    testWidgets(
      'Appbar keeps no back inside the workspace shell; tracked=$tracked',
      (tester) async {
        final host = _Host(providesPageBack: true, tracked: tracked);
        addTearDown(host.dispose);
        await tester.pumpWidget(
          host.wrap(const Scaffold(body: Appbar(title: Text('Logs')))),
        );
        expect(find.text('Logs'), findsOneWidget);
        expect(find.byIcon(Icons.arrow_back), findsNothing);
        expect(find.byTooltip('Back'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Appbar outside the shell keeps its back button', (tester) async {
    final host = _Host(providesPageBack: false);
    addTearDown(host.dispose);
    await tester.pumpWidget(
      host.wrap(const Scaffold(body: Appbar(title: Text('Logs')))),
    );
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SliverAppbar drops the automatic back inside the shell', (
    tester,
  ) async {
    final host = _Host(providesPageBack: true);
    addTearDown(host.dispose);
    await _pushSliverPage(tester, host);
    expect(find.text('Detail'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    expect(find.byTooltip('Back'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SliverAppbar keeps the automatic back outside the shell', (
    tester,
  ) async {
    final host = _Host(providesPageBack: false);
    addTearDown(host.dispose);
    await _pushSliverPage(tester, host);
    expect(find.byTooltip('Back'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tracked workspace page dedups under any desktop chrome', (
    tester,
  ) async {
    // Hosts and tests may mount a tracked page under the plain desktop chrome
    // without the workspace's own per-tab scope; the page still belongs to
    // the shell's page area.
    final host = _Host(providesPageBack: false, tracked: true);
    addTearDown(host.dispose);
    await tester.pumpWidget(
      host.wrap(const Scaffold(body: Appbar(title: Text('Details')))),
    );
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final entry in <String, Widget Function()>{
    'SliverSearchBar': () => CustomScrollView(
      slivers: [SliverSearchBar(controller: SearchBarController())],
    ),
    'AppSearchBar': () => AppSearchBar(controller: SearchBarController()),
  }.entries) {
    testWidgets('${entry.key} drops its back button inside the shell', (
      tester,
    ) async {
      final host = _Host(providesPageBack: true);
      addTearDown(host.dispose);
      await tester.pumpWidget(host.wrap(Scaffold(body: entry.value())));
      expect(find.byType(BackButton), findsNothing);
      expect(find.byTooltip('Back'), findsNothing);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('${entry.key} keeps its back button outside the shell', (
      tester,
    ) async {
      final host = _Host(providesPageBack: false);
      addTearDown(host.dispose);
      await tester.pumpWidget(host.wrap(Scaffold(body: entry.value())));
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
