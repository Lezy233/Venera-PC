import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/app_shell/workspace/vertical_tab_list.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';
import 'package:venera_next/components/workspace_comic_drag.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/workspace_record.dart';

WorkspaceTabRecord _tab(String title) => WorkspaceTabRecord(
  routes: [
    WorkspaceRouteRecord(
      kind: WorkspacePageKind.home,
      arguments: {'title': title},
    ),
  ],
);

void main() {
  setUp(() => workspaceTabDragActive.value = false);

  Future<WorkspaceRecord> pumpList(
    WidgetTester tester, {
    List<String> titles = const ['One', 'Two', 'Three'],
    String? activeTitle,
    ValueChanged<WorkspaceRouteRecord>? onOpenBackground,
    VoidCallback? onNewTab,
    VoidCallback? onOpenSettings,
    bool settingsOpen = false,
    ValueChanged<String>? onActivate,
    ValueChanged<String>? onClose,
    ValueChanged<(int, int)>? onReorder,
  }) async {
    final tabs = [for (final title in titles) _tab(title)];
    final record = WorkspaceRecord(
      directory: '/isolated',
      tabs: tabs,
      activeId: tabs
          .firstWhere((tab) => tab.current.arguments['title'] == activeTitle)
          .id,
      recent: [tabs.first.id],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              height: 520,
              child: StatefulBuilder(
                builder: (context, setState) => VerticalTabList(
                  record: record,
                  activate: (id) {
                    onActivate?.call(id);
                    setState(() => record.activate(id));
                  },
                  close: (id) {
                    onClose?.call(id);
                    setState(() => record.close(id));
                  },
                  newTab: () => onNewTab?.call(),
                  onOpenSettings: () => onOpenSettings?.call(),
                  settingsOpen: settingsOpen,
                  reorder: (oldIndex, newIndex) {
                    onReorder?.call((oldIndex, newIndex));
                    setState(() => record.reorder(oldIndex, newIndex));
                  },
                  openBackground: (route, {activateNow = false}) {
                    onOpenBackground?.call(route);
                    final tab = WorkspaceTabRecord(routes: [route]);
                    setState(() {
                      record.add(tab, background: true);
                      if (activateNow) record.activate(tab.id);
                    });
                  },
                ),
              ),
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

  List<String> order(WorkspaceRecord record) => [
    for (final tab in record.tabs) tab.current.arguments['title'] as String,
  ];

  Future<void> dragTab(
    WidgetTester tester,
    WorkspaceRecord record,
    int index,
    double dy,
  ) async {
    final gesture = await tester.startGesture(
      tester.getCenter(tabFor(record, index)),
    );
    await tester.pump();
    const steps = 10;
    for (var step = 0; step < steps; step++) {
      await gesture.moveBy(Offset(0, dy / steps));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(workspaceTabDragActive.value, isFalse);
  }

  testWidgets('fixed entries are ordered, focusable and always create tabs', (
    tester,
  ) async {
    final opened = <WorkspaceRouteRecord>[];
    final record = await pumpList(
      tester,
      titles: const ['Initial'],
      activeTitle: 'Initial',
      onOpenBackground: opened.add,
    );
    const kinds = [
      WorkspacePageKind.search,
      WorkspacePageKind.home,
      WorkspacePageKind.favorites,
      WorkspacePageKind.explore,
      WorkspacePageKind.categories,
    ];
    const labels = ['Search', 'Home', 'Favorites', 'Explore', 'Categories'];
    final positions = <double>[];
    for (var i = 0; i < kinds.length; i++) {
      final finder = find.byKey(
        ValueKey('vertical-tab-entry-${kinds[i].name}'),
      );
      expect(finder, findsOneWidget);
      expect(tester.widget(finder), isA<IconButton>());
      expect(find.byTooltip(labels[i]), findsOneWidget);
      expect(
        find.descendant(of: finder, matching: find.byTooltip('Close tab')),
        findsNothing,
      );
      positions.add(tester.getCenter(finder).dx);
    }
    for (var i = 1; i < positions.length; i++) {
      expect(positions[i], greaterThan(positions[i - 1]));
    }

    final favorites = find.byKey(
      const ValueKey('vertical-tab-entry-favorites'),
    );
    await tester.tap(favorites);
    await tester.pumpAndSettle();
    await tester.tap(favorites);
    await tester.pumpAndSettle();

    expect(opened, hasLength(2));
    expect(opened.every((r) => r.kind == WorkspacePageKind.favorites), isTrue);
    final favoriteTabs = record.tabs
        .where((tab) => tab.current.kind == WorkspacePageKind.favorites)
        .toList();
    expect(favoriteTabs, hasLength(2));
    expect(favoriteTabs[0].id, isNot(favoriteTabs[1].id));
    expect(record.activeId, favoriteTabs[1].id);

    // Every fixed entry calls openBackground with activateNow: true.
    for (final kind in kinds) {
      await tester.tap(find.byKey(ValueKey('vertical-tab-entry-${kind.name}')));
      await tester.pumpAndSettle();
    }
    expect(opened.map((r) => r.kind).skip(2), kinds);
    expect(record.activeId, record.tabs.last.id);
  });

  testWidgets('fixed entries are not draggable and open no context menu', (
    tester,
  ) async {
    final reorders = <(int, int)>[];
    final record = await pumpList(
      tester,
      titles: const ['One', 'Two', 'Three'],
      activeTitle: 'Two',
      onReorder: reorders.add,
    );
    final activeId = record.activeId;
    final before = order(record);

    final favorites = find.byKey(
      const ValueKey('vertical-tab-entry-favorites'),
    );
    final gesture = await tester.startGesture(tester.getCenter(favorites));
    await gesture.moveBy(const Offset(0, 140));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(reorders, isEmpty);
    expect(order(record), before);
    expect(record.activeId, activeId);

    await tester.tap(
      tabFor(record, 0),
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuItem), findsNothing);
    expect(find.text('Move left'), findsNothing);
    expect(find.text('Move right'), findsNothing);
    expect(find.byType(WorkspaceWindowDragArea), findsNothing);
  });

  testWidgets('ordinary tabs reorder vertically and keep the active tab', (
    tester,
  ) async {
    final reorders = <(int, int)>[];
    final record = await pumpList(
      tester,
      titles: const ['One', 'Two', 'Three'],
      activeTitle: 'Two',
      onReorder: reorders.add,
    );
    final activeId = record.activeId;

    await dragTab(tester, record, 0, 52);
    expect(reorders, [(0, 1)]);
    expect(order(record), ['Two', 'One', 'Three']);
    expect(record.activeId, activeId);

    await dragTab(tester, record, 2, -52);
    expect(reorders.last, (2, 1));
    expect(order(record), ['Two', 'Three', 'One']);
    expect(record.activeId, activeId);
  });

  testWidgets('tabs show titles, active state, close and activate on tap', (
    tester,
  ) async {
    final activated = <String>[];
    final closed = <String>[];
    final record = await pumpList(
      tester,
      titles: const ['One', 'Two'],
      activeTitle: 'Two',
      onActivate: activated.add,
      onClose: closed.add,
    );
    final secondId = record.tabs[1].id;
    final firstId = record.tabs[0].id;

    expect(find.text('One'), findsOneWidget);
    expect(find.text('Two'), findsOneWidget);
    expect(find.byTooltip('Close tab'), findsNWidgets(2));
    final semantics = tester.widgetList<Semantics>(
      find.descendant(of: tabFor(record, 1), matching: find.byType(Semantics)),
    );
    expect(semantics.any((s) => s.properties.selected == true), isTrue);

    await tester.tap(find.text('One'));
    await tester.pumpAndSettle();
    expect(activated, [firstId]);
    expect(record.activeId, firstId);

    await tester.tap(
      find.descendant(
        of: tabFor(record, 1),
        matching: find.byTooltip('Close tab'),
      ),
    );
    await tester.pumpAndSettle();
    expect(closed, [secondId]);
    expect(order(record), ['One']);
  });

  testWidgets(
    'fixed entries sit at the top and settings at bottom left without a new tab row',
    (tester) async {
      final settingsCalls = <String>[];
      final record = await pumpList(
        tester,
        titles: const ['One', 'Two'],
        activeTitle: 'One',
        onOpenSettings: () => settingsCalls.add('settings'),
      );
      final listRect = tester.getRect(find.byType(VerticalTabList));
      final settingsButton = find.byKey(
        const ValueKey('vertical-tab-settings'),
      );
      expect(find.byKey(const ValueKey('vertical-tab-new')), findsNothing);
      expect(find.byTooltip('New tab'), findsNothing);
      expect(settingsButton, findsOneWidget);
      expect(find.byTooltip('Settings'), findsOneWidget);

      final firstEntry = tester.getRect(
        find.byKey(const ValueKey('vertical-tab-entry-search')),
      );
      final firstTab = tester.getRect(tabFor(record, 0));
      final settingsRect = tester.getRect(settingsButton);
      expect(firstEntry.top, greaterThanOrEqualTo(listRect.top));
      expect(firstEntry.top - listRect.top, lessThanOrEqualTo(16));
      expect(firstEntry.bottom, lessThanOrEqualTo(firstTab.top));
      expect(firstTab.bottom, lessThanOrEqualTo(settingsRect.top));

      // Settings sits at the bottom-left corner of the sidebar.
      expect(listRect.bottom - settingsRect.bottom, lessThanOrEqualTo(16));
      expect(settingsRect.left - listRect.left, lessThanOrEqualTo(16));

      // The settings entry is the same square icon button as the fixed
      // entries: no text label, same hit height, icon size and color.
      final settingsIcon = find.descendant(
        of: settingsButton,
        matching: find.byIcon(Icons.settings_outlined),
      );
      expect(settingsIcon, findsOneWidget);
      expect(
        find.descendant(of: settingsButton, matching: find.text('Settings')),
        findsNothing,
      );
      expect(settingsRect.height, firstEntry.height);
      expect(settingsRect.width, settingsRect.height);
      final scheme = Theme.of(tester.element(settingsButton)).colorScheme;
      final settingsWidget = tester.widget<IconButton>(settingsButton);
      final entryWidget = tester.widget<IconButton>(
        find.byKey(const ValueKey('vertical-tab-entry-search')),
      );
      expect(
        tester.widget<Icon>(settingsIcon).size,
        tester
            .widget<Icon>(
              find.descendant(
                of: find.byKey(const ValueKey('vertical-tab-entry-search')),
                matching: find.byType(Icon),
              ),
            )
            .size,
      );
      expect(tester.widget<Icon>(settingsIcon).size, AppSizes.shellIconSize);
      expect(settingsWidget.color, scheme.shellForeground);
      expect(entryWidget.color, scheme.shellForeground);
      expect(settingsWidget.style?.shape, entryWidget.style?.shape);
      // Unselected until the settings fixed page opens.
      expect(settingsWidget.isSelected, isFalse);

      await tester.tap(settingsButton);
      await tester.pumpAndSettle();
      expect(settingsCalls, ['settings']);
    },
  );

  testWidgets(
    'settings button shows the selected state while settings is open',
    (tester) async {
      await pumpList(
        tester,
        titles: const ['One'],
        activeTitle: 'One',
        settingsOpen: true,
      );
      final button = find.byKey(const ValueKey('vertical-tab-settings'));
      final widget = tester.widget<IconButton>(button);
      final scheme = Theme.of(tester.element(button)).colorScheme;
      expect(widget.isSelected, isTrue);
      expect(
        widget.style?.backgroundColor?.resolve({WidgetState.selected}),
        scheme.accentContainer.withValues(alpha: AppOpacity.selectedContainer),
      );
      // The fixed entries above keep their plain, unselected appearance.
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('vertical-tab-entry-search')),
            )
            .isSelected,
        isNull,
      );
    },
  );

  testWidgets(
    'fixed entry and settings buttons are keyboard focusable and activate with Enter',
    (tester) async {
      final opened = <WorkspaceRouteRecord>[];
      var settings = 0;
      await pumpList(
        tester,
        titles: const ['One'],
        activeTitle: 'One',
        onOpenBackground: opened.add,
        onOpenSettings: () => settings++,
      );

      Future<void> activateWithEnter(Finder button) async {
        final icon = find.descendant(of: button, matching: find.byType(Icon));
        expect(icon, findsWidgets);
        final node = Focus.of(
          tester.element(icon.first),
          createDependency: false,
        );
        expect(node.canRequestFocus, isTrue);
        node.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
      }

      final favoritesEntry = find.byKey(
        const ValueKey('vertical-tab-entry-favorites'),
      );
      final settingsButton = find.byKey(
        const ValueKey('vertical-tab-settings'),
      );

      await activateWithEnter(favoritesEntry);
      expect(opened, hasLength(1));
      expect(opened.single.kind, WorkspacePageKind.favorites);
      expect(settings, 0);

      await activateWithEnter(settingsButton);
      expect(opened, hasLength(1));
      expect(settings, 1);
    },
  );

  testWidgets('blank double tap and tab double tap semantics', (tester) async {
    final newTabs = <String>[];
    var activated = 0;
    final record = await pumpList(
      tester,
      titles: const ['One', 'Two'],
      activeTitle: 'One',
      onNewTab: () => newTabs.add('new'),
      onActivate: (_) => activated++,
    );

    // Blank space under the two tabs, above the bottom settings button.
    final lastTab = tester.getRect(tabFor(record, 1));
    final settings = tester.getRect(
      find.byKey(const ValueKey('vertical-tab-settings')),
    );
    final blank = Offset(100, (lastTab.bottom + settings.top) / 2);
    expect(blank.dy, greaterThan(lastTab.bottom));
    expect(blank.dy, lessThan(settings.top));
    await tester.tapAt(blank);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(blank);
    await tester.pumpAndSettle();
    expect(newTabs, hasLength(1));

    await tester.tap(tabFor(record, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(tabFor(record, 0));
    await tester.pumpAndSettle();
    expect(newTabs, hasLength(1));
    expect(activated, greaterThanOrEqualTo(1));
  });

  testWidgets(
    'comic drop opens background routes and long titles do not overflow',
    (tester) async {
      final opened = <(WorkspaceRouteRecord, bool?)>[];
      final tabs = [
        _tab('A very long tab title that must truncate without overflow'),
      ];
      final record = WorkspaceRecord(
        directory: '/isolated',
        tabs: tabs,
        activeId: tabs.first.id,
        recent: [tabs.first.id],
      );
      WorkspaceRouteRecord? received;
      bool? receivedActivateNow;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: AppSizes.bookshelfWidth,
                  child: VerticalTabList(
                    record: record,
                    activate: (_) {},
                    close: (_) {},
                    newTab: () {},
                    onOpenSettings: () {},
                    reorder: (_, _) {},
                    openBackground: (route, {activateNow = false}) {
                      received = route;
                      receivedActivateNow = activateNow;
                      opened.add((route, activateNow));
                    },
                  ),
                ),
                Draggable<WorkspaceComicDrag>(
                  data: WorkspaceComicDrag([
                    WorkspaceRouteRecord(
                      kind: WorkspacePageKind.comic,
                      arguments: {'id': 'comic-1', 'sourceKey': 's'},
                    ),
                  ]),
                  feedback: const SizedBox(width: 20, height: 20),
                  child: const SizedBox(
                    width: 80,
                    height: 80,
                    child: Text('drag source'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(VerticalTabList)).width,
        AppSizes.bookshelfWidth,
      );
      expect(tester.takeException(), isNull);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('drag source')),
      );
      await tester.pump();
      await gesture.moveTo(tester.getCenter(tabFor(record, 0)));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(opened, hasLength(1));
      expect(received!.arguments['id'], 'comic-1');
      expect(receivedActivateNow, isFalse);
    },
  );

  testWidgets('active tab is an inset rounded block without row dividers', (
    tester,
  ) async {
    final record = await pumpList(
      tester,
      titles: const ['One', 'Two'],
      activeTitle: 'Two',
    );
    final listRect = tester.getRect(find.byType(VerticalTabList));
    final row = tabFor(record, 1);
    final scheme = Theme.of(tester.element(row)).colorScheme;
    final materialFinder = find.descendant(
      of: row,
      matching: find.byType(Material),
    );
    final block = tester.getRect(materialFinder.first);
    expect(block.left - listRect.left, AppSpacing.sm);
    expect(listRect.right - block.right, AppSpacing.sm);
    expect(tester.getRect(row).height, AppSizes.workspaceTabHeight);

    final material = tester.widget<Material>(materialFinder.first);
    expect(
      material.color,
      scheme.accentContainer.withValues(alpha: AppOpacity.selectedContainer),
    );
    // Superellipse corners (`design-spec.md` §1, §2.2), radius unchanged.
    expect(material.shape, appSuperellipse(radius: AppRadius.md));

    // Inactive rows keep the card surface instead of a full-width fill.
    final inactive = tester.widget<Material>(
      find
          .descendant(of: tabFor(record, 0), matching: find.byType(Material))
          .first,
    );
    expect(inactive.color, Colors.transparent);

    // The row paints no straight bottom divider: only the rounded focus
    // outline (transparent while unfocused) belongs to the block.
    final decoration =
        tester
                .widget<DecoratedBox>(
                  find
                      .descendant(of: row, matching: find.byType(DecoratedBox))
                      .first,
                )
                .decoration
            as ShapeDecoration;
    expect(decoration.shape, isA<RoundedSuperellipseBorder>());
    expect(
      (decoration.shape as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(AppRadius.md),
    );
    expect(
      (decoration.shape as RoundedSuperellipseBorder).side,
      BorderSide(color: Colors.transparent, width: AppSizes.hairline),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'inactive tab hovers with AppOpacity.hover and focus shows an accent outline',
    (tester) async {
      final record = await pumpList(
        tester,
        titles: const ['One', 'Two'],
        activeTitle: 'Two',
      );
      final row = tabFor(record, 0);
      final scheme = Theme.of(tester.element(row)).colorScheme;
      Finder material() =>
          find.descendant(of: row, matching: find.byType(Material)).first;

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(600, 700));
      await tester.pump();
      await mouse.moveTo(tester.getCenter(row));
      await tester.pump();
      expect(
        tester.widget<Material>(material()).color,
        Color.alphaBlend(
          scheme.onSurface.withValues(alpha: AppOpacity.hover),
          Colors.transparent,
        ),
      );

      await mouse.moveTo(const Offset(600, 700));
      await tester.pump();
      expect(tester.widget<Material>(material()).color, Colors.transparent);

      final decorated = find
          .descendant(of: row, matching: find.byType(DecoratedBox))
          .first;
      tester
          .widget<InkWell>(
            find.descendant(of: row, matching: find.byType(InkWell)).first,
          )
          .focusNode!
          .requestFocus();
      await tester.pump();
      await tester.pump();
      final box =
          tester.widget<DecoratedBox>(decorated).decoration as ShapeDecoration;
      expect(
        (box.shape as RoundedSuperellipseBorder).side,
        BorderSide(color: scheme.accent, width: AppSizes.hairline),
      );
      expect(
        (box.shape as RoundedSuperellipseBorder).borderRadius,
        BorderRadius.circular(AppRadius.md),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a lifted tab floats a superellipse plate instead of the default '
      'rectangular proxy', (tester) async {
    final record = await pumpList(tester, activeTitle: 'One');
    final row = tabFor(record, 0);
    final scheme = Theme.of(tester.element(row)).colorScheme;

    final gesture = await tester.startGesture(tester.getCenter(row));
    await tester.pump();
    for (var step = 0; step < 10; step++) {
      await gesture.moveBy(const Offset(0, 6));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 200));

    // The framework's default proxy is a rectangular `Material` whose
    // elevation animates 0 → 6 (`design-spec.md` §4 不变式 ③).
    expect(
      tester
          .widgetList<Material>(find.byType(Material))
          .where((material) => material.elevation > 0),
      isEmpty,
      reason: '拖动代理不得再用框架默认的 elevation Material',
    );

    final proxy = find.byKey(const ValueKey('vertical-tab-drag-proxy'));
    expect(proxy, findsOneWidget);
    final decoration =
        tester.widget<DecoratedBox>(proxy).decoration as ShapeDecoration;
    expect(decoration.color, scheme.contentSurfaceRaised);
    expect(decoration.shape, isA<RoundedSuperellipseBorder>());
    final shape = decoration.shape as RoundedSuperellipseBorder;
    expect(shape.borderRadius, BorderRadius.circular(AppRadius.md));
    expect(
      shape.side,
      BorderSide(color: scheme.shellBorder, width: AppSizes.hairline),
    );
    // The lift animation has finished, so the floating shadow is at full
    // strength and the plate keeps the resting tab block's geometry.
    expect(
      decoration.shadows?.first.blurRadius,
      AppShadows.floating(scheme).first.blurRadius,
    );
    expect(
      tester.getRect(proxy).left -
          tester.getRect(find.byType(VerticalTabList)).left,
      AppSpacing.sm,
    );

    await gesture.up();
    await tester.pumpAndSettle();
    expect(proxy, findsNothing);
    expect(workspaceTabDragActive.value, isFalse);
    expect(tester.takeException(), isNull);
  });
}
