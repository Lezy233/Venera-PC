import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/floating_nav_scope.dart';
import 'package:venera_next/components/select.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/favorites/favorites_manager.dart';
import 'package:venera_next/features/favorites/favorites_page.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/favorites/local_favorites_page.dart';
import 'package:venera_next/features/favorites/side_bar.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/global_preference_store.dart';
import 'package:venera_next/routing/app_navigation.dart';

/// The favorites page header owns both sidebar switches now that the shell no
/// longer renders favorites-only ones (`design-spec.md` §7.5): the leading
/// folder-bar switch and the actions side view & filter switch.

const _kFolderBarSwitch = ValueKey('favorites-folder-bar-switch');
const _kViewFilterSwitch = ValueKey('favorites-view-filter-switch');
const _kFolderTree = ValueKey('favorites-sidebar-tree');

Future<void> _flush(WidgetTester tester, Future<void> operation) async {
  var done = false;
  Object? error;
  operation.then(
    (_) => done = true,
    onError: (Object e) {
      error = e;
      done = true;
    },
  );
  for (var i = 0; i < 500 && !done; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(done, isTrue);
  expect(error, isNull);
  await tester.pump();
}

/// Drains the admitted settings queue and lets the animations settle, so a
/// persisted preference is readable from the live settings map.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await _flush(tester, appdata.writeImplicitData());
  await tester.pumpAndSettle();
}

GlobalPreferenceStore _prefs() => GlobalPreferenceStore(appdata.settings);

LocalFavoritesManager? _manager;
HistoryManager? _history;

Widget _host(Widget child) => FavoritesScope(
  manager: _manager!,
  child: HistoryScope(
    manager: _history!,
    child: MaterialApp(
      navigatorKey: appNavigation.rootNavigatorKey,
      home: Scaffold(body: child),
    ),
  ),
);

Future<void> _prepare(
  WidgetTester tester, {
  required double width,
  int extraFolders = 0,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final root = Directory.systemTemp.createTempSync('favorites-header-');
  final previousPath = App.dataPath;
  final previousCache = App.cachePath;
  final previousSettings = Map<String, dynamic>.from(
    appdata.toJson()['settings'] as Map,
  );
  final previousImplicit = Map<String, dynamic>.from(appdata.implicitData);
  App.dataPath = root.path;
  App.cachePath = root.path;
  appdata.settings['language'] = 'en-US';
  appdata.settings['disableSyncFields'] = '';
  appdata.settings['workspaceTabBarPosition'] = 'top';
  appdata.settings['favoritesFilterPanelOpen'] = false;
  appdata.implicitData = {
    'local_favorites_read_filter': 'All',
    'favoriteFolder': {'name': 'A', 'isNetwork': false},
  };
  final manager = LocalFavoritesManager.independent();
  final history = HistoryManager.create();
  _manager = manager;
  _history = history;
  await tester.runAsync(() async {
    await manager.init();
    await history.init();
    await manager.createFolder('A');
    await manager.createFolder('B');
    for (var i = 1; i <= extraFolders; i++) {
      await manager.createFolder('Folder ${i.toString().padLeft(2, '0')}');
    }
  });
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('window_manager'),
    (_) async => false,
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      await appdata.writeImplicitData();
      await manager.closeAndWait();
      history.close();
    });
    _manager = null;
    _history = null;
    previousSettings.forEach((key, value) => appdata.settings[key] = value);
    appdata.implicitData = previousImplicit;
    App.dataPath = previousPath;
    App.cachePath = previousCache;
    root.deleteSync(recursive: true);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      null,
    );
  });
}

/// The `IconButton` rendered inside one of the header switch widgets.
IconButton _iconButton(WidgetTester tester, Key key) =>
    tester.widget<IconButton>(
      find.descendant(of: find.byKey(key), matching: find.byType(IconButton)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  testWidgets(
    'wide header switches fold the folder bar and toggle the right panel',
    (tester) async {
      await _prepare(tester, width: 1280);
      await tester.pumpWidget(_host(const FavoritesPage()));
      await tester.pumpAndSettle();

      expect(find.byKey(_kFolderBarSwitch), findsOneWidget);
      expect(find.byKey(_kViewFilterSwitch), findsOneWidget);
      expect(_iconButton(tester, _kFolderBarSwitch).onPressed, isNotNull);
      expect(_iconButton(tester, _kViewFilterSwitch).onPressed, isNotNull);
      // The switch is the favorites page header's own, not a shell control.
      expect(
        find.descendant(
          of: find.byType(LocalFavoritesPage),
          matching: find.byKey(_kFolderBarSwitch),
        ),
        findsOneWidget,
      );
      expect(find.byTooltip('Toggle left sidebar'), findsOneWidget);

      // The wide folder bar is a page-internal panel.
      final tree = find.byKey(_kFolderTree);
      expect(tree, findsOneWidget);
      expect(tester.getTopLeft(tree).dx, 0);

      // Folding it hides the bar, gives the width back and persists.
      await tester.tap(find.byKey(_kFolderBarSwitch));
      await _settle(tester);
      expect(tester.getTopLeft(tree).dx, lessThan(0));
      expect(
        _prefs().read(LayoutPreferences.favoritesSidebarCollapsed),
        isTrue,
      );
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('favorites-body'))).dx,
        0,
      );

      // The preference survives a fresh page instance.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(const FavoritesPage()));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(_kFolderTree)).dx, lessThan(0));

      // Expanding restores the bar in place.
      await tester.tap(find.byKey(_kFolderBarSwitch));
      await _settle(tester);
      expect(tester.getTopLeft(find.byKey(_kFolderTree)).dx, 0);
      expect(
        _prefs().read(LayoutPreferences.favoritesSidebarCollapsed),
        isFalse,
      );

      // The view & filter switch toggles the right panel in wide layouts.
      expect(find.text('Sort'), findsNothing);
      await tester.tap(find.byKey(_kViewFilterSwitch));
      await _settle(tester);
      expect(find.text('Sort'), findsOneWidget);
      expect(_prefs().read(LayoutPreferences.favoritesFilterPanelOpen), isTrue);
      await tester.tap(find.byKey(_kViewFilterSwitch));
      await _settle(tester);
      expect(find.text('Sort'), findsNothing);
      expect(
        _prefs().read(LayoutPreferences.favoritesFilterPanelOpen),
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'wide folder selection keeps the bar open and its scroll position',
    (tester) async {
      await _prepare(tester, width: 1280, extraFolders: 24);
      await tester.pumpWidget(_host(const FavoritesPage()));
      await tester.pumpAndSettle();

      final tree = find.byKey(_kFolderTree);
      final scrollable = find
          .descendant(of: tree, matching: find.byType(Scrollable))
          .first;
      final position = tester.state<ScrollableState>(scrollable).position;
      position.jumpTo(140);
      await tester.pumpAndSettle();
      final offset = position.pixels;
      expect(offset, greaterThan(0));

      final target = find.descendant(
        of: tree,
        matching: find.text('Folder 04'),
      );
      expect(target.hitTestable(), findsOneWidget);
      await tester.tap(target);
      await _settle(tester);

      expect(
        tester
            .widget<LocalFavoritesPage>(find.byType(LocalFavoritesPage))
            .folder,
        'Folder 04',
      );
      // Selecting a folder only switches the directory: the bar stays open
      // and keeps the scroll position it had.
      expect(tester.getTopLeft(tree).dx, 0);
      expect(tester.state<ScrollableState>(scrollable).position.pixels, offset);
      expect(
        _prefs().read(LayoutPreferences.favoritesSidebarCollapsed),
        isFalse,
      );
      expect(
        find.byKey(const ValueKey('favorites-side-selector')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'narrow header folder switch opens the overlay selector and selecting closes it',
    (tester) async {
      await _prepare(tester, width: 390);
      await tester.pumpWidget(_host(const FavoritesPage()));
      await tester.pumpAndSettle();

      final chooser = find.byWidgetPredicate(
        (widget) => widget is FavoritesFolderSidebar && widget.withAppbar,
      );
      // Narrow layouts slide the page tree out and keep the overlay selector.
      expect(tester.getTopLeft(find.byKey(_kFolderTree)).dx, lessThan(0));
      expect(chooser, findsNothing);

      await tester.tap(find.byKey(_kFolderBarSwitch));
      await tester.pumpAndSettle();
      expect(chooser, findsOneWidget);

      // Choosing a folder switches the content and closes the selector.
      await tester.tap(find.descendant(of: chooser, matching: find.text('B')));
      await _settle(tester);
      expect(chooser, findsNothing);
      expect(
        tester
            .widget<LocalFavoritesPage>(find.byType(LocalFavoritesPage))
            .folder,
        'B',
      );

      // CloseButton returns to the content without changing the folder.
      await tester.tap(find.byKey(_kFolderBarSwitch));
      await tester.pumpAndSettle();
      expect(chooser, findsOneWidget);
      await tester.tap(
        find.descendant(of: chooser, matching: find.byType(CloseButton)),
      );
      await tester.pumpAndSettle();
      expect(chooser, findsNothing);
      expect(
        tester
            .widget<LocalFavoritesPage>(find.byType(LocalFavoritesPage))
            .folder,
        'B',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'view & filter switch lights up for a non-default sort or an active filter',
    (tester) async {
      await _prepare(tester, width: 1280);
      await tester.pumpWidget(_host(const FavoritesPage()));
      await tester.pumpAndSettle();
      final accent = Theme.of(
        tester.element(find.byKey(_kViewFilterSwitch)),
      ).colorScheme.accent;
      expect(_iconButton(tester, _kViewFilterSwitch).color, isNull);

      Select selectFor(String title) => tester.widget<Select>(
        find.descendant(
          of: find.widgetWithText(ListTile, title),
          matching: find.byType(Select),
        ),
      );
      Future<void> togglePanel() async {
        await tester.tap(find.byKey(_kViewFilterSwitch));
        await _settle(tester);
      }

      // A non-default sort keeps the indicator on once the panel is closed.
      await togglePanel();
      selectFor('Sort').onTap!(1);
      await _settle(tester);
      await togglePanel();
      expect(find.text('Sort'), findsNothing);
      expect(_iconButton(tester, _kViewFilterSwitch).color, accent);

      // Back to the manual default clears it.
      await togglePanel();
      selectFor('Sort').onTap!(0);
      await _settle(tester);
      await togglePanel();
      expect(_iconButton(tester, _kViewFilterSwitch).color, isNull);

      // A reading-status filter lights it up on its own.
      await togglePanel();
      selectFor('Filter reading status').onTap!(1);
      await _settle(tester);
      await togglePanel();
      expect(_iconButton(tester, _kViewFilterSwitch).color, accent);
      expect(tester.takeException(), isNull);
    },
  );

  // The folder bar is a nested panel at the content's top-left corner, where
  // the folded floating nav capsule overlays the content (`design-spec.md`
  // §4, §7.5). It cannot spare the capsule's width, so it steps its first row
  // below the capsule while the capsule is on screen.
  final capsuleBottom = AppSpacing.sm + AppSizes.floatingNavHeight;

  Widget folderBarHost({required bool capsuleVisible, required Widget bar}) =>
      _host(
        FloatingNavScope(
          visible: capsuleVisible,
          child: SizedBox(width: 240, height: 600, child: bar),
        ),
      );

  FavoritesFolderSidebar folderBar({required bool withAppbar}) =>
      FavoritesFolderSidebar(
        withAppbar: withAppbar,
        selectedFolder: 'A',
        isNetworkSelected: false,
        onFolderSelected: (isNetwork, folder) {},
        onClose: () {},
      );

  testWidgets('the wide folder bar steps below the floating capsule and back', (
    tester,
  ) async {
    await _prepare(tester, width: 1280);

    await tester.pumpWidget(
      folderBarHost(capsuleVisible: false, bar: folderBar(withAppbar: false)),
    );
    await tester.pumpAndSettle();
    final title = find.descendant(
      of: find.byType(FavoritesFolderSidebar),
      matching: find.text('Local'),
    );
    final atRest = tester.getRect(title).top;
    expect(atRest, lessThan(capsuleBottom));

    await tester.pumpWidget(
      folderBarHost(capsuleVisible: true, bar: folderBar(withAppbar: false)),
    );
    await tester.pumpAndSettle();
    // The first group header clears the capsule instead of sitting under it.
    expect(tester.getRect(title).top, greaterThanOrEqualTo(capsuleBottom));
    // Rows stay reachable and clickable below the capsule.
    final folder = find.descendant(
      of: find.byType(FavoritesFolderSidebar),
      matching: find.text('B'),
    );
    expect(folder.hitTestable(), findsOneWidget);
    await tester.tap(folder);
    await tester.pump();

    // The capsule leaves: the bar returns to its leading edge.
    await tester.pumpWidget(
      folderBarHost(capsuleVisible: false, bar: folderBar(withAppbar: false)),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(title).top, atRest);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the wide folder bar panel top inset scales continuously with '
      'capsuleProgress', (tester) async {
    await _prepare(tester, width: 1280);
    final title = find.descendant(
      of: find.byType(FavoritesFolderSidebar),
      matching: find.text('Local'),
    );

    await tester.pumpWidget(
      _host(
        FloatingNavScope(
          visible: false,
          capsuleProgress: 0,
          child: SizedBox(
            width: 240,
            height: 600,
            child: folderBar(withAppbar: false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final atRest = tester.getRect(title).top;

    await tester.pumpWidget(
      _host(
        FloatingNavScope(
          visible: false,
          capsuleProgress: 0.5,
          child: SizedBox(
            width: 240,
            height: 600,
            child: folderBar(withAppbar: false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(title).top - atRest, closeTo(26, 1e-6));

    await tester.pumpWidget(
      folderBarHost(capsuleVisible: true, bar: folderBar(withAppbar: false)),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(title).top - atRest, closeTo(52, 1e-6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the narrow folder selector clears the floating capsule', (
    tester,
  ) async {
    await _prepare(tester, width: 390);

    await tester.pumpWidget(
      folderBarHost(capsuleVisible: false, bar: folderBar(withAppbar: true)),
    );
    await tester.pumpAndSettle();
    final close = find.descendant(
      of: find.byType(FavoritesFolderSidebar),
      matching: find.byType(CloseButton),
    );
    final atRest = tester.getRect(close).top;
    expect(atRest, lessThan(capsuleBottom));

    await tester.pumpWidget(
      folderBarHost(capsuleVisible: true, bar: folderBar(withAppbar: true)),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(close).top, greaterThanOrEqualTo(capsuleBottom));
    final title = find.descendant(
      of: find.byType(FavoritesFolderSidebar),
      matching: find.text('Folders'),
    );
    expect(tester.getRect(title).left, greaterThan(AppSpacing.sm));
    expect(close.hitTestable(), findsOneWidget);
    await tester.tap(close);
    await tester.pump();

    await tester.pumpWidget(
      folderBarHost(capsuleVisible: false, bar: folderBar(withAppbar: true)),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(close).top, atRest);
    expect(tester.takeException(), isNull);
  });

  // The content pane sits after the expanded folder bar, so its own header
  // lies past the capsule's trailing edge and yields nothing; folding the bar
  // back to the leading edge restores the whole inset (`design-spec.md` §4).
  testWidgets(
    'an expanded folder bar leaves the content header no capsule indent',
    (tester) async {
      await _prepare(tester, width: 1280);
      await tester.pumpWidget(
        FloatingNavScope(visible: true, child: _host(const FavoritesPage())),
      );
      await tester.pumpAndSettle();

      double contentYield() => tester
          .renderObject<RenderFloatingNavLeadingYield>(
            find.descendant(
              of: find.byType(LocalFavoritesPage),
              matching: find.byType(FloatingNavLeadingYield),
            ),
          )
          .yieldedWidth;
      double bodyLeft() =>
          tester.getTopLeft(find.byKey(const ValueKey('favorites-body'))).dx;
      Rect headerSwitch() => tester.getRect(find.byKey(_kFolderBarSwitch));

      // Expanded folder bar: the content starts well past the capsule.
      expect(
        bodyLeft(),
        greaterThanOrEqualTo(AppSizes.floatingNavLeadingInset),
      );
      expect(contentYield(), 0);
      expect(headerSwitch().left, bodyLeft() + AppSpacing.sm);

      // Folding the bar puts the content back at the leading edge, so its
      // header yields the whole capsule inset for its folder switch.
      await tester.tap(find.byKey(_kFolderBarSwitch));
      await _settle(tester);
      expect(bodyLeft(), 0);
      expect(contentYield(), AppSizes.floatingNavLeadingInset);
      expect(
        headerSwitch().left,
        AppSpacing.sm + AppSizes.floatingNavLeadingInset,
      );

      // Without the capsule the header keeps its own leading edge.
      await tester.pumpWidget(_host(const FavoritesPage()));
      await tester.pumpAndSettle();
      expect(contentYield(), 0);
      expect(headerSwitch().left, bodyLeft() + AppSpacing.sm);
      expect(tester.takeException(), isNull);
    },
  );
}
