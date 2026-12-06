import 'dart:async';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/gesture.dart';
import 'package:venera_next/components/workspace_page_scope.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/search/aggregated_search_page.dart';
import 'package:venera_next/features/search/search_result_page.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/res.dart';
import 'package:venera_next/foundation/workspace_record.dart';

import '../../support/comic_source_fixture.dart';
import '../../support/creator_search_source.dart';

class _PendingSearchSource extends ComicSourceFixture {
  _PendingSearchSource() : super(key: 'pending');

  final completer = Completer<Res<List<Comic>>>();
  var requests = 0;

  @override
  String get name => 'Loading platform';

  @override
  SearchPageData get searchPageData => SearchPageData(null, (_, _, _) {
    requests++;
    return completer.future;
  }, null);
}

class _UnsupportedSearchSource extends ComicSourceFixture {
  _UnsupportedSearchSource() : super(key: 'unsupported');

  @override
  SearchPageData? get searchPageData => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, dynamic> previousSettings;
  late List<CreatorSearchSource> sources;
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('search-collapse-');
    App.dataPath = root.path;
    App.cachePath = root.path;
    App.isInitialized = false;
    previousSettings = Map<String, dynamic>.from(
      appdata.toJson()['settings'] as Map,
    );
    appdata.settings['language'] = 'en-US';
    appdata.settings['searchSources'] = ['a', 'b'];
    appdata.settings['defaultSearchTarget'] = '_aggregated_';
    appdata.settings['defaultSearchProfile'] = null;
    appdata.settings['searchProfiles'] = <Object>[];
    sources = [
      CreatorSearchSource('a', displayName: 'Platform A'),
      CreatorSearchSource('b', displayName: 'Platform B'),
    ];
    configureComicSourceRegistry(
      all: () => sources,
      find: (key) => sources.where((source) => source.key == key).firstOrNull,
      fromIntKey: (_) => null,
      isEmpty: () => false,
    );
  });

  tearDown(() {
    App.dataPath = Directory.systemTemp.path;
    root.deleteSync(recursive: true);
    previousSettings.forEach((key, value) => appdata.settings[key] = value);
    configureComicSourceRegistry(
      all: () => <ComicSource>[],
      find: (_) => null,
      fromIntKey: (_) => null,
      isEmpty: () => true,
    );
  });

  Future<void> pumpAggregate(
    WidgetTester tester, {
    WorkspacePageBinding? binding,
  }) async {
    const page = Scaffold(body: AggregatedSearchPage(keyword: 'Book'));
    await tester.pumpWidget(
      MaterialApp(
        home: binding == null
            ? page
            : WorkspacePageScope(binding: binding, child: page),
      ),
    );
    await tester.pumpAndSettle();
  }

  WorkspacePageBinding workspaceBinding(
    WorkspaceRouteRecord record,
    VoidCallback onChanged,
  ) {
    final binding = WorkspacePageBinding(record, onChanged);
    addTearDown(binding.dispose);
    return binding;
  }

  Finder sourceHeader(String title) => find
      .ancestor(
        of: find.text(title),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Row &&
              widget.children.any(
                (child) =>
                    child is Semantics && child.properties.expanded != null,
              ),
        ),
      )
      .first;

  void expectAtTrailingEdge(WidgetTester tester, Finder button, String title) {
    final header = sourceHeader(title);
    expect(tester.widget<Row>(header).children, hasLength(2));
    final headerRect = tester.getRect(header);
    final buttonRect = tester.getRect(button);
    expect(buttonRect.right, moreOrLessEquals(headerRect.right, epsilon: 8));
    expect(buttonRect.center.dy, moreOrLessEquals(headerRect.center.dy));
    expect(buttonRect.left, greaterThan(headerRect.center.dx));
  }

  testWidgets('collapse preserves loaded results and source request count', (
    tester,
  ) async {
    await pumpAggregate(tester);

    final result = find.text('Controlled result 1 · Platform A');
    expect(result, findsOneWidget);
    expect(sources.first.requests, hasLength(1));

    await tester.tap(find.byTooltip('Collapse').first);
    await tester.pump();

    expect(result, findsNothing);
    expect(find.text('Platform A'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(sources.first.requests, hasLength(1));

    await tester.tap(find.byTooltip('Expand').first);
    await tester.pump();

    expect(result, findsOneWidget);
    expect(sources.first.requests, hasLength(1));
  });

  testWidgets('collapsed source is captured and restored with workspace view', (
    tester,
  ) async {
    final originalRecord = WorkspaceRouteRecord(
      kind: WorkspacePageKind.aggregatedSearch,
      arguments: {'keyword': 'Book'},
    );
    final originalBinding = workspaceBinding(originalRecord, () {});
    await pumpAggregate(tester, binding: originalBinding);
    await tester.tap(find.byTooltip('Collapse').first);
    await tester.pump();

    final saved = Map<String, dynamic>.from(
      originalRecord.view['aggregate-search'] as Map,
    );
    expect(saved['collapsed'], ['a']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    final restoredRecord = WorkspaceRouteRecord(
      kind: WorkspacePageKind.aggregatedSearch,
      arguments: {'keyword': 'Book'},
      view: {'aggregate-search': saved},
    );
    final restoredBinding = workspaceBinding(restoredRecord, () {});
    await pumpAggregate(tester, binding: restoredBinding);

    expect(find.byTooltip('Expand'), findsOneWidget);
    expect(find.byTooltip('Collapse'), findsOneWidget);
    expect(find.text('Controlled result 1 · Platform A'), findsNothing);
    expect(restoredRecord.view['aggregate-search'], saved);
  });

  testWidgets('legacy workspace view without collapsed restores expanded', (
    tester,
  ) async {
    final record = WorkspaceRouteRecord(
      kind: WorkspacePageKind.aggregatedSearch,
      arguments: {'keyword': 'Book'},
      view: {
        'aggregate-search': {
          'keyword': 'Book',
          'input': 'Book',
          'scroll': 0,
          'sources': [
            {'sourceKey': 'a', 'options': <String>[]},
            {'sourceKey': 'b', 'options': <String>[]},
          ],
        },
      },
    );
    final binding = workspaceBinding(record, () {});
    await pumpAggregate(tester, binding: binding);

    expect(find.byTooltip('Collapse'), findsNWidgets(2));
    expect(find.byTooltip('Expand'), findsNothing);
    expect(find.text('Controlled result 1 · Platform A'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing and unsupported sources both collapse with summary', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final unsupported = _UnsupportedSearchSource();
    configureComicSourceRegistry(
      all: () => [unsupported],
      find: (key) => key == unsupported.key ? unsupported : null,
      fromIntKey: (_) => null,
      isEmpty: () => false,
    );
    final record = WorkspaceRouteRecord(
      kind: WorkspacePageKind.aggregatedSearch,
      arguments: {'keyword': 'Book'},
      view: {
        'aggregate-search': {
          'keyword': 'Book',
          'input': 'Book',
          'scroll': 0,
          'sources': [
            {'sourceKey': 'missing', 'options': <String>[]},
            {'sourceKey': 'unsupported', 'options': <String>[]},
          ],
        },
      },
    );
    final binding = workspaceBinding(record, () {});
    await pumpAggregate(tester, binding: binding);

    expect(find.byTooltip('Collapse'), findsNWidgets(2));
    final expandedHeight = tester.getRect(sourceHeader('missing')).height;
    await tester.tap(find.byTooltip('Collapse').first);
    await tester.pump();
    await tester.tap(find.byTooltip('Collapse').first);
    await tester.pump();

    expect(find.byTooltip('Expand'), findsNWidgets(2));
    expect(find.text('missing'), findsOneWidget);
    expect(find.text('unsupported'), findsOneWidget);
    expect(find.text('Search source unavailable: missing'), findsOneWidget);
    expect(find.text('Search source unavailable: unsupported'), findsOneWidget);
    expectAtTrailingEdge(tester, find.byTooltip('Expand').first, 'missing');
    expectAtTrailingEdge(tester, find.byTooltip('Expand').last, 'unsupported');
    expect(tester.getRect(sourceHeader('missing')).height, expandedHeight);
    expect(tester.getRect(sourceHeader('unsupported')).height, expandedHeight);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'collapse button stays at title row trailing edge in narrow layout',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 700);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await pumpAggregate(tester);

      final expandedHeight = tester.getRect(sourceHeader('Platform A')).height;
      expectAtTrailingEdge(
        tester,
        find.byTooltip('Collapse').first,
        'Platform A',
      );
      expectAtTrailingEdge(
        tester,
        find.byTooltip('Collapse').last,
        'Platform B',
      );
      await tester.tap(find.byTooltip('Collapse').first);
      await tester.pump();
      expectAtTrailingEdge(tester, find.byTooltip('Expand'), 'Platform A');
      expect(tester.getRect(sourceHeader('Platform A')).height, expandedHeight);

      tester.view.physicalSize = const Size(360, 700);
      await tester.pump();
      expectAtTrailingEdge(tester, find.byTooltip('Expand'), 'Platform A');
      expect(tester.getRect(sourceHeader('Platform A')).height, expandedHeight);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Expand'));
      await tester.pump();
      expectAtTrailingEdge(
        tester,
        find.byTooltip('Collapse').first,
        'Platform A',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('loading source collapse keeps summary and trailing geometry', (
    tester,
  ) async {
    final pending = _PendingSearchSource();
    appdata.settings['searchSources'] = ['pending'];
    configureComicSourceRegistry(
      all: () => [pending],
      find: (key) => key == pending.key ? pending : null,
      fromIntKey: (_) => null,
      isEmpty: () => false,
    );
    addTearDown(() {
      if (!pending.completer.isCompleted) {
        pending.completer.complete(Res(<Comic>[]));
      }
    });
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AggregatedSearchPage(keyword: 'Book')),
      ),
    );
    await tester.pump();

    final expandedHeight = tester
        .getRect(sourceHeader('Loading platform'))
        .height;
    await tester.tap(find.byTooltip('Collapse'));
    await tester.pump();

    expect(find.text('Loading'), findsOneWidget);
    expectAtTrailingEdge(tester, find.byTooltip('Expand'), 'Loading platform');
    expect(
      tester.getRect(sourceHeader('Loading platform')).height,
      expandedHeight,
    );
    expect(pending.requests, 1);

    pending.completer.complete(
      Res([
        Comic(
          'Loaded while collapsed',
          '',
          'pending-book',
          null,
          null,
          '',
          pending.key,
          null,
          null,
        ),
      ]),
    );
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
    expectAtTrailingEdge(tester, find.byTooltip('Expand'), 'Loading platform');
    expect(pending.requests, 1);
  });

  testWidgets('collapse toggle never opens the single source page', (
    tester,
  ) async {
    await pumpAggregate(tester);

    await tester.tap(find.byTooltip('Collapse').first);
    await tester.pumpAndSettle();

    expect(find.byType(SearchResultPage), findsNothing);
    expect(find.text('Platform A'), findsOneWidget);
    expect(find.text('Platform B'), findsOneWidget);

    await tester.tap(find.byTooltip('Expand').first);
    await tester.pumpAndSettle();

    expect(find.byType(SearchResultPage), findsNothing);
  });

  testWidgets('title area still opens the single source page', (tester) async {
    await pumpAggregate(tester);

    await tester.tap(find.text('Platform A'));
    await tester.pumpAndSettle();

    expect(find.byType(SearchResultPage), findsOneWidget);
  });

  testWidgets('Tab Enter Space operate collapse with focus and semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpAggregate(tester);

    var titleFocused = false;
    final focusLimit = find
        .byType(Focus, skipOffstage: false)
        .evaluate()
        .length;
    for (var i = 0; i <= focusLimit; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final inkWell = FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<ClickInkWell>();
      final tile = inkWell?.child;
      if (tile is ListTile &&
          find
              .descendant(
                of: find.byWidget(tile),
                matching: find.text('Platform A'),
              )
              .evaluate()
              .isNotEmpty) {
        titleFocused = true;
        break;
      }
    }
    expect(titleFocused, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final button = FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<IconButton>();
    expect(button?.tooltip, 'Collapse');
    final originalFocus = FocusManager.instance.primaryFocus;

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(find.byTooltip('Expand'), findsOneWidget);
    expect(find.text('Controlled result 1 · Platform A'), findsNothing);
    expect(FocusManager.instance.primaryFocus, same(originalFocus));
    final collapsedNode = tester.getSemantics(
      find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.expanded == false,
      ),
    );
    expect(collapsedNode.getSemanticsData().flagsCollection.isButton, isTrue);
    expect(
      collapsedNode.getSemanticsData().flagsCollection.isExpanded,
      Tristate.isFalse,
    );
    expect(collapsedNode.getSemanticsData().label, 'Expand');

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();

    expect(find.text('Controlled result 1 · Platform A'), findsOneWidget);
    expect(FocusManager.instance.primaryFocus, same(originalFocus));
    expect(sources.first.requests, hasLength(1));

    semantics.dispose();
  });
}
