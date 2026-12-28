import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/floating_nav_scope.dart';
import 'package:venera_next/components/workspace_page_scope.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/reader/top_bar.dart';
import 'package:venera_next/foundation/workspace_record.dart';

/// The desktop workspace shell owns page back whenever the page area sits in a
/// `DesktopChromeScope(providesPageBack: true)` (or a tracked
/// `WorkspacePageScope` under desktop chrome) and renders its controls in the
/// merged row, the sidebar header or the folded floating capsule. The reader
/// tool row must not add a second back button then, and must yield
/// [AppSizes.floatingNavLeadingInset] while the capsule overlays the content
/// (`design-spec.md` §4, §7.1). Immersive reading hides the shell chrome, so
/// the reader keeps its own back (§7.4).
class _Host {
  _Host({
    this.providesPageBack = false,
    this.tracked = false,
    this.floatingNav,
    this.immersive = false,
  });

  final bool providesPageBack;
  final bool tracked;
  final bool? floatingNav;
  final bool immersive;

  late final DesktopChromeController chrome = DesktopChromeController();
  late final WorkspacePageBinding binding = WorkspacePageBinding(
    WorkspaceRouteRecord(kind: WorkspacePageKind.home),
    () {},
  );

  Widget wrap(Widget child) {
    if (immersive) {
      chrome.setReaderActions(
        const DesktopReaderActions(
          openSettings: _noop,
          openChapters: _noop,
          toggleThumbnails: _noop,
          immersive: true,
        ),
      );
    }
    Widget scoped = DesktopChromeScope(
      controller: chrome,
      providesPageBack: providesPageBack,
      child: MaterialApp(home: child),
    );
    if (tracked) {
      scoped = WorkspacePageScope(binding: binding, child: scoped);
    }
    if (floatingNav != null) {
      scoped = FloatingNavScope(visible: floatingNav!, child: scoped);
    }
    return scoped;
  }

  void dispose() {
    chrome.dispose();
    binding.dispose();
  }
}

void _noop() {}

Widget _readerTopBar({required VoidCallback onBack, List<Widget>? actions}) =>
    SizedBox(
      height: 56,
      child: ReaderTopBar(
        title: 'Book',
        chapterTitle: 'Chapter 1',
        actions:
            actions ??
            [
              IconButton(
                tooltip: 'Reader settings',
                icon: const Icon(Icons.settings),
                onPressed: _noop,
              ),
            ],
        onBack: onBack,
      ),
    );

Finder _inTopBar(Finder matching) =>
    find.descendant(of: find.byType(ReaderTopBar), matching: matching);

double _yieldedWidth(WidgetTester tester) => tester
    .renderObject<RenderFloatingNavLeadingYield>(
      _inTopBar(find.byType(FloatingNavLeadingYield)),
    )
    .yieldedWidth;

void main() {
  testWidgets('inside the shell the reader tool row drops its own back', (
    tester,
  ) async {
    final host = _Host(providesPageBack: true, tracked: true);
    addTearDown(host.dispose);
    var exits = 0;
    await tester.pumpWidget(
      host.wrap(
        Scaffold(
          body: Column(children: [_readerTopBar(onBack: () => exits++)]),
        ),
      ),
    );

    expect(_inTopBar(find.byType(BackButton)), findsNothing);
    expect(_inTopBar(find.byTooltip('Back')), findsNothing);
    expect(find.byTooltip('Back'), findsNothing);
    expect(find.text('Book'), findsOneWidget);
    expect(find.text('Chapter 1'), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
    expect(_yieldedWidth(tester), 0);
    expect(exits, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('partial capsule progress yields a proportional leading inset '
      'while the capsule morphs in', (tester) async {
    final host = _Host(providesPageBack: true, tracked: true);
    addTearDown(host.dispose);
    await tester.pumpWidget(
      host.wrap(
        Scaffold(
          body: Column(
            children: [
              FloatingNavScope(
                visible: false,
                capsuleProgress: 0.25,
                child: _readerTopBar(onBack: () {}),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_yieldedWidth(tester), closeTo(44, 1e-6));
    await tester.pumpWidget(
      host.wrap(
        Scaffold(
          body: Column(
            children: [
              FloatingNavScope(
                visible: false,
                capsuleProgress: 0.75,
                child: _readerTopBar(onBack: () {}),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_yieldedWidth(tester), closeTo(132, 1e-6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the visible capsule makes the tool row yield 176 and keeps '
      'title and tools on the capsule row', (tester) async {
    final host = _Host(
      providesPageBack: true,
      tracked: true,
      floatingNav: true,
    );
    addTearDown(host.dispose);
    await tester.pumpWidget(
      host.wrap(
        Scaffold(
          body: Column(children: [_readerTopBar(onBack: _noop)]),
        ),
      ),
    );

    expect(_yieldedWidth(tester), AppSizes.floatingNavLeadingInset);
    expect(AppSizes.floatingNavLeadingInset, 176);
    expect(_inTopBar(find.byType(BackButton)), findsNothing);
    // The blank band still drags the window while the capsule shares the row.
    expect(
      _inTopBar(find.byKey(FloatingNavScope.headerDragAreaKey)),
      findsOneWidget,
    );

    final band = tester.getRect(
      _inTopBar(find.byType(FloatingNavLeadingYield)),
    );
    final title = tester.getRect(find.text('Book'));
    final chapter = tester.getRect(find.text('Chapter 1'));
    final settings = tester.getRect(find.byIcon(Icons.settings));
    // The capsule occupies the leading 176 of the row; the title starts after
    // it and the trailing tools stay to the title's right.
    expect(title.left, greaterThanOrEqualTo(band.left + 176));
    expect(chapter.left, greaterThanOrEqualTo(band.left + 176));
    expect(settings.left, greaterThan(title.left));
    expect(settings.left, greaterThan(chapter.left));
    expect(settings.right, lessThanOrEqualTo(band.right));
    expect(title.center.dy, greaterThan(band.top));
    expect(title.center.dy, lessThan(band.bottom));
    expect(settings.center.dy, greaterThan(band.top));
    expect(settings.center.dy, lessThan(band.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('without the capsule the shell header keeps the tool row at its '
      'leading edge', (tester) async {
    final host = _Host(providesPageBack: true, tracked: true);
    addTearDown(host.dispose);
    await tester.pumpWidget(
      host.wrap(
        Scaffold(
          body: Column(children: [_readerTopBar(onBack: _noop)]),
        ),
      ),
    );

    final band = tester.getRect(
      _inTopBar(find.byType(FloatingNavLeadingYield)),
    );
    final title = tester.getRect(find.text('Book'));
    expect(_yieldedWidth(tester), 0);
    expect(title.left, greaterThanOrEqualTo(band.left));
    expect(title.left, lessThan(band.left + 176));
    expect(_inTopBar(find.byType(BackButton)), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('outside the shell the reader keeps its own working back', (
    tester,
  ) async {
    final host = _Host();
    addTearDown(host.dispose);
    var exits = 0;
    await tester.pumpWidget(
      host.wrap(
        Scaffold(
          body: Column(children: [_readerTopBar(onBack: () => exits++)]),
        ),
      ),
    );

    expect(_inTopBar(find.byType(BackButton)), findsOneWidget);
    expect(_yieldedWidth(tester), 0);
    await tester.tap(_inTopBar(find.byType(BackButton)));
    await tester.pump();
    expect(exits, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tracked page under bare desktop chrome also drops its back '
      'and still keeps the reader exit callback', (tester) async {
    // Hosts may mount the reader page under desktop chrome without the
    // workspace's per-tab scope; the page still belongs to the shell.
    final host = _Host(tracked: true);
    addTearDown(host.dispose);
    var exits = 0;
    await tester.pumpWidget(
      host.wrap(
        Scaffold(
          body: Column(children: [_readerTopBar(onBack: () => exits++)]),
        ),
      ),
    );

    expect(_inTopBar(find.byType(BackButton)), findsNothing);
    expect(_yieldedWidth(tester), 0);
    expect(exits, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('immersive reading hides the shell chrome and restores the '
      'reader back button', (tester) async {
    final host = _Host(providesPageBack: true, tracked: true, immersive: true);
    addTearDown(host.dispose);
    var exits = 0;
    await tester.pumpWidget(
      host.wrap(
        Scaffold(
          body: Column(children: [_readerTopBar(onBack: () => exits++)]),
        ),
      ),
    );

    // The capsule is gone in immersive reading, so nothing yields.
    expect(_yieldedWidth(tester), 0);
    expect(_inTopBar(find.byType(BackButton)), findsOneWidget);
    await tester.tap(_inTopBar(find.byType(BackButton)));
    await tester.pump();
    expect(exits, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the reader tool row drags the window from its blank band while '
      'its back and settings buttons keep priority', (tester) async {
    final host = _Host();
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
    var exits = 0;
    var settingsTaps = 0;
    await tester.pumpWidget(
      host.wrap(
        Scaffold(
          body: Column(
            children: [
              _readerTopBar(
                onBack: () => exits++,
                actions: [
                  IconButton(
                    tooltip: 'Reader settings',
                    icon: const Icon(Icons.settings),
                    onPressed: () => settingsTaps++,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    // The blank band is a window-drag layer, like a page header's
    // (`design-spec.md` §4, §7.1).
    expect(
      _inTopBar(find.byKey(FloatingNavScope.headerDragAreaKey)),
      findsOneWidget,
    );

    // Blank band right of the title: the window follows the pointer.
    final title = tester.getRect(find.text('Book'));
    await tester.dragFrom(
      Offset(title.right + 80, title.center.dy),
      const Offset(0, 120),
    );
    await tester.pumpAndSettle();
    expect(calls, contains('startDragging'));
    expect(exits, 0);
    expect(settingsTaps, 0);

    // Buttons above the drag layer keep their own gestures.
    await tester.tap(_inTopBar(find.byTooltip('Reader settings')));
    await tester.pump();
    expect(settingsTaps, 1);
    await tester.tap(_inTopBar(find.byType(BackButton)));
    await tester.pump();
    expect(exits, 1);

    // A drag that starts on a button belongs to the button, not the window.
    final drags = calls.where((method) => method == 'startDragging').length;
    await tester.dragFrom(
      tester.getCenter(_inTopBar(find.byTooltip('Reader settings'))),
      const Offset(0, 120),
    );
    await tester.pumpAndSettle();
    expect(calls.where((method) => method == 'startDragging').length, drags);
    expect(tester.takeException(), isNull);
  });
}
