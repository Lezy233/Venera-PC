import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/appbar.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/floating_nav_scope.dart';
import 'package:venera_next/components/workspace_page_scope.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/workspace_record.dart';

/// The desktop workspace wraps a tab's page area in a chrome scope that owns
/// page back, and tracked pages additionally carry a [WorkspacePageScope].
/// A modal or single-column page inherits only the shell's root chrome, which
/// does not own page back. See `design-spec.md` §7.1.
///
/// [floatingNav] mounts the scope `BookshelfWorkspace` publishes around its
/// content, so headers can be checked with and without the folded capsule
/// (`design-spec.md` §4).
class _Host {
  _Host({
    required this.providesPageBack,
    this.tracked = false,
    this.floatingNav = false,
  });

  final bool providesPageBack;

  /// Only tracked workspace pages own a [WorkspacePageScope]; auxiliary pages
  /// such as history and local comics do not.
  final bool tracked;

  /// Whether the folded floating nav capsule currently overlays the content.
  final bool floatingNav;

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
    if (floatingNav) {
      scoped = FloatingNavScope(visible: true, child: scoped);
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

  // The capsule shares the header's row instead of reserving a band above it
  // (`design-spec.md` §4, §7.1): the header yields 176 on its leading side
  // while the capsule is visible and nothing at all when it is not.
  final insetFinder = find.byType(FloatingNavLeadingYield);
  final dragAreaFinder = find.byKey(FloatingNavScope.headerDragAreaKey);

  double yieldedWidth(WidgetTester tester) => tester
      .renderObject<RenderFloatingNavLeadingYield>(insetFinder)
      .yieldedWidth;

  for (final entry in <String, Widget Function()>{
    'Appbar': () => const Scaffold(body: Appbar(title: Text('Detail'))),
    'SliverAppbar': () => const Scaffold(
      body: CustomScrollView(slivers: [SliverAppbar(title: Text('Detail'))]),
    ),
    'SliverSearchBar': () => Scaffold(
      body: CustomScrollView(
        slivers: [SliverSearchBar(controller: SearchBarController())],
      ),
    ),
    'AppSearchBar': () =>
        Scaffold(body: AppSearchBar(controller: SearchBarController())),
  }.entries) {
    testWidgets('${entry.key} yields the capsule inset and adds a drag layer', (
      tester,
    ) async {
      final host = _Host(providesPageBack: true, floatingNav: true);
      addTearDown(host.dispose);
      await tester.pumpWidget(host.wrap(entry.value()));

      expect(insetFinder, findsOneWidget);
      expect(yieldedWidth(tester), AppSizes.floatingNavLeadingInset);
      expect(AppSizes.floatingNavLeadingInset, 176);
      expect(dragAreaFinder, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('${entry.key} keeps its leading edge without the capsule', (
      tester,
    ) async {
      final host = _Host(providesPageBack: true);
      addTearDown(host.dispose);
      await tester.pumpWidget(host.wrap(entry.value()));

      expect(yieldedWidth(tester), 0);
      // The drag background stays: a blank header band always drags the window.
      expect(dragAreaFinder, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the header keeps title, leading button and actions on one row '
      'after the capsule inset', (tester) async {
    final host = _Host(providesPageBack: true, floatingNav: true);
    addTearDown(host.dispose);
    await tester.pumpWidget(
      host.wrap(
        Scaffold(
          body: Appbar(
            leading: IconButton(
              onPressed: () {},
              icon: const Icon(Icons.menu),
              tooltip: 'Folders',
            ),
            title: const Text('Detail'),
            actions: [
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.more_horiz),
                tooltip: 'More',
              ),
            ],
          ),
        ),
      ),
    );

    final band = tester.getRect(insetFinder);
    expect(yieldedWidth(tester), AppSizes.floatingNavLeadingInset);
    final leading = tester.getRect(find.byIcon(Icons.menu));
    final title = tester.getRect(find.text('Detail'));
    final more = tester.getRect(find.byIcon(Icons.more_horiz));
    // Everything starts after the yield and stays on the same horizontal row.
    expect(leading.left, greaterThanOrEqualTo(band.left + 176));
    expect(title.left, greaterThan(leading.right));
    expect(more.left, greaterThan(title.right));
    expect(leading.center.dy, title.center.dy);
    expect(more.center.dy, title.center.dy);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a header inside a pane that already starts past the capsule '
      'yields nothing and keeps the full inset elsewhere', (tester) async {
    final host = _Host(providesPageBack: true, floatingNav: true);
    addTearDown(host.dispose);

    // The capsule covers `[0, 176]` of the content's leading edge, so a header
    // whose pane starts past that band overlaps none of it
    // (`design-spec.md` §4).
    Future<void> pumpAtOffset(double offset) async {
      await tester.pumpWidget(
        host.wrap(
          Scaffold(
            body: Row(
              children: [
                const SizedBox(width: 280),
                Expanded(
                  child: FloatingNavHorizontalOffset(
                    offset: offset,
                    child: const CustomScrollView(
                      slivers: [SliverAppbar(title: Text('Detail'))],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    await pumpAtOffset(AppSizes.floatingNavLeadingInset);
    expect(yieldedWidth(tester), 0);
    final title = tester.getRect(find.text('Detail'));
    // The row keeps its own leading edge: no extra blank band before it.
    expect(title.left, 280 + 8 + 16);

    // A pane that only partly overlaps the capsule yields just the rest.
    await pumpAtOffset(AppSizes.floatingNavLeadingInset / 2);
    expect(yieldedWidth(tester), AppSizes.floatingNavLeadingInset / 2);

    // A pane at the content's leading edge still yields the whole inset.
    await pumpAtOffset(0);
    expect(yieldedWidth(tester), AppSizes.floatingNavLeadingInset);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a header drags the window from its blank band without '
      'swallowing its controls', (tester) async {
    final host = _Host(providesPageBack: true, floatingNav: true);
    addTearDown(host.dispose);
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (call) async {
        calls.add(call.method);
        return false;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('window_manager'),
        null,
      ),
    );
    var titleTaps = 0;
    var actionTaps = 0;
    await tester.pumpWidget(
      host.wrap(
        Scaffold(
          body: Appbar(
            title: GestureDetector(
              onTap: () => titleTaps++,
              child: const Text('Detail'),
            ),
            actions: [
              IconButton(
                onPressed: () => actionTaps++,
                icon: const Icon(Icons.more_horiz),
              ),
            ],
          ),
        ),
      ),
    );

    // Blank band right of the title: the window follows the pointer.
    final title = tester.getRect(find.text('Detail'));
    await tester.dragFrom(
      Offset(title.right + 80, title.center.dy),
      const Offset(0, 120),
    );
    await tester.pumpAndSettle();
    expect(calls, contains('startDragging'));
    expect(actionTaps, 0);
    expect(titleTaps, 0);

    // Buttons and the clickable title keep priority over the drag layer.
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pump();
    expect(actionTaps, 1);
    await tester.tap(find.text('Detail'));
    await tester.pump();
    expect(titleTaps, 1);

    // A drag that starts on the clickable title belongs to the title, not to
    // the window.
    final drags = calls.where((method) => method == 'startDragging').length;
    await tester.dragFrom(title.center, const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(calls.where((method) => method == 'startDragging').length, drags);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the search field keeps priority over the header drag layer', (
    tester,
  ) async {
    final host = _Host(providesPageBack: true, floatingNav: true);
    addTearDown(host.dispose);
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (call) async {
        calls.add(call.method);
        return false;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('window_manager'),
        null,
      ),
    );
    final controller = SearchBarController();
    await tester.pumpWidget(
      host.wrap(Scaffold(body: AppSearchBar(controller: controller))),
    );

    expect(yieldedWidth(tester), AppSizes.floatingNavLeadingInset);
    await tester.enterText(find.byType(TextField), 'query');
    expect(controller.text, 'query');

    // Dragging inside the field selects text; it never moves the window.
    final field = tester.getRect(find.byType(TextField));
    await tester.dragFrom(field.center, const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(calls, isNot(contains('startDragging')));
    expect(tester.takeException(), isNull);
  });

  // Pages whose first row is a tab strip rather than an app bar (explore,
  // categories) still share the capsule's row, so their strip yields the
  // capsule's width on the leading side (`design-spec.md` §4). Strips nested
  // inside a page — chapter tabs, filter dialogs — keep their own leading edge.
  Widget tabStrip({required bool avoidFloatingNav}) => DefaultTabController(
    length: 2,
    child: Scaffold(
      body: AppTabBar(
        avoidFloatingNav: avoidFloatingNav,
        tabs: const [
          Tab(text: 'Explore'),
          Tab(text: 'Category'),
        ],
      ),
    ),
  );

  testWidgets('a page-level tab strip keeps its first tab clear of the '
      'capsule', (tester) async {
    final host = _Host(providesPageBack: true, floatingNav: true);
    addTearDown(host.dispose);
    await tester.pumpWidget(host.wrap(tabStrip(avoidFloatingNav: true)));
    await tester.pumpAndSettle();

    expect(AppSizes.floatingNavLeadingInset, 176);
    expect(
      tester.getRect(find.text('Explore')).left,
      greaterThanOrEqualTo(AppSizes.floatingNavLeadingInset),
    );
    // Only the scrolling row moves: the strip keeps its full-width surface and
    // divider.
    expect(tester.getSize(find.byType(AppTabBar)).width, 800);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the strip returns to its leading edge once the capsule leaves', (
    tester,
  ) async {
    final host = _Host(providesPageBack: true);
    addTearDown(host.dispose);
    await tester.pumpWidget(host.wrap(tabStrip(avoidFloatingNav: true)));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('Explore')).left,
      lessThan(AppSizes.floatingNavLeadingInset),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a page-level tab strip interpolates its yield by capsule '
      'progress during morph', (tester) async {
    final host = _Host(providesPageBack: true);
    addTearDown(host.dispose);
    await tester.pumpWidget(
      host.wrap(
        FloatingNavScope(
          visible: false,
          child: tabStrip(avoidFloatingNav: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final restLeft = tester.getRect(find.text('Explore')).left;
    await tester.pumpWidget(
      host.wrap(
        FloatingNavScope(
          visible: false,
          capsuleProgress: 0.5,
          child: tabStrip(avoidFloatingNav: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final halfLeft = tester.getRect(find.text('Explore')).left;
    expect(
      halfLeft - restLeft,
      closeTo(AppSizes.floatingNavLeadingInset * 0.5, 1e-3),
    );

    await tester.pumpWidget(
      host.wrap(
        FloatingNavScope(
          visible: true,
          capsuleProgress: 1,
          child: tabStrip(avoidFloatingNav: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final fullLeft = tester.getRect(find.text('Explore')).left;
    expect(
      fullLeft - halfLeft,
      closeTo(AppSizes.floatingNavLeadingInset * 0.5, 1e-3),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a nested tab strip keeps its leading edge under the capsule', (
    tester,
  ) async {
    final host = _Host(providesPageBack: true, floatingNav: true);
    addTearDown(host.dispose);
    await tester.pumpWidget(host.wrap(tabStrip(avoidFloatingNav: false)));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('Explore')).left,
      lessThan(AppSizes.floatingNavLeadingInset),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a narrow header converges the capsule yield instead of '
      'overflowing', (tester) async {
    final host = _Host(providesPageBack: true, floatingNav: true);
    addTearDown(host.dispose);

    // A nested panel that cannot spare the whole 176 inset keeps the width its
    // own content needs and yields only the rest, so the row never overflows
    // because of the capsule (`design-spec.md` §4, exception E-17).
    Future<double> yieldIn240(double rowWidth) async {
      await tester.pumpWidget(
        host.wrap(
          Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 240,
                child: FloatingNavLeadingYield(
                  inset: AppSizes.floatingNavLeadingInset,
                  child: SizedBox(width: rowWidth, height: 36),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      return yieldedWidth(tester);
    }

    // 100 needed of 240 leaves 140 to yield — less than the 176 asked for.
    expect(AppSizes.floatingNavLeadingInset, 176);
    expect(await yieldIn240(100), 140);
    // A row that needs the whole width yields nothing at all.
    expect(await yieldIn240(240), 0);
    expect(await yieldIn240(300), 0);
  });
}
