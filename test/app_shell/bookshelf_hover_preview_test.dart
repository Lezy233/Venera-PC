import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/bookshelf_preview.dart';
import 'package:venera_next/components/bookshelf_workspace.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/navigation_bar.dart';
import 'package:venera_next/components/window_frame.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;

const _previewKey = ValueKey('bookshelf-hover-preview');
const _contentKey = ValueKey('hover-preview-content');
const _previewSearchKey = ValueKey('hover-preview-search');

void _noop() {}

Offset _edgeHotZonePoint(WidgetTester tester) {
  final rect = tester.getRect(
    find.byKey(const ValueKey('bookshelf-edge-hot-zone')),
  );
  // Stay clear of the Linux virtual window frame's 8px resize strip, which
  // sits outside the inset content but overlaps this test coordinate space.
  return Offset(rect.left + rect.width * 0.75, 450);
}

/// Per-test global state: app data directory, language, implicit preferences,
/// view metrics and the window_manager channel.
///
/// The preview claims live in process-wide singletons (`bookshelf_preview.dart`),
/// so every case resets them before mounting and after unmounting.
class _Environment {
  _Environment._(
    this.tester,
    this.root,
    this.previousImplicit,
    this.previousLanguage,
  );

  factory _Environment.begin(
    WidgetTester tester, {
    required bool expanded,
    Size size = const Size(1400, 900),
  }) {
    final root = Directory.systemTemp.createTempSync('bookshelf-preview-');
    final environment = _Environment._(
      tester,
      root,
      Map<String, dynamic>.of(appdata.implicitData),
      appdata.settings['language'],
    );
    App.dataPath = root.path;
    appdata.settings['language'] = 'en-US';
    appdata.implicitData
      ..clear()
      ..['bookshelfExpanded'] = expanded;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (_) async => false,
    );
    resetBookshelfPreview();
    workspaceTabDragActive.value = false;
    return environment;
  }

  final WidgetTester tester;
  final Directory root;
  final Map<String, dynamic> previousImplicit;
  final dynamic previousLanguage;

  Future<void> dispose({DesktopChromeController? chrome}) async {
    await tester.pumpWidget(const SizedBox());
    resetBookshelfPreview();
    workspaceTabDragActive.value = false;
    chrome?.dispose();
    appdata.implicitData = previousImplicit;
    appdata.settings['language'] = previousLanguage;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      null,
    );
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    root.deleteSync(recursive: true);
  }
}

/// Production shell: merged top-bar switch + real `NaviPane` bookshelf
/// navigation, so hover/click/keyboard exercise the actual widgets.
class _Shell {
  _Shell(this.environment, this.chrome);

  final _Environment environment;
  final DesktopChromeController chrome;
  final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();
  int searchCalls = 0;
  int settingsCalls = 0;

  WidgetTester get tester => environment.tester;
  Finder get preview => find.byKey(_previewKey);
  Finder get content => find.byKey(_contentKey);
  Finder get toggle => find.byTooltip('Toggle bookshelf');
  double get contentLeft => tester.getTopLeft(content).dx;
  File get implicitFile => File('${environment.root.path}/implicitData.json');

  Future<void> dispose() => environment.dispose(chrome: chrome);
}

Future<_Shell> _pumpShell(
  WidgetTester tester, {
  required bool expanded,
  Size size = const Size(1400, 900),
  Widget? page,
}) async {
  final environment = _Environment.begin(
    tester,
    expanded: expanded,
    size: size,
  );
  final shell = _Shell(environment, DesktopChromeController());
  addTearDown(shell.dispose);
  shell.chrome.bindGlobalActions(
    openSettings: () => shell.settingsCalls++,
    openSearch: () => shell.searchCalls++,
    navigate: (_) {},
    back: _noop,
  );
  await tester.pumpWidget(
    MaterialApp(
      home: DesktopChromeScope(
        controller: shell.chrome,
        child: WindowFrame(
          NaviPane(
            bookshelf: true,
            paneItems: [
              PaneItemEntry(
                label: 'Favorites',
                icon: Icons.book_outlined,
                activeIcon: Icons.book,
              ),
              PaneItemEntry(
                label: 'Explore',
                icon: Icons.explore_outlined,
                activeIcon: Icons.explore,
              ),
            ],
            paneActions: [
              PaneActionEntry(
                label: 'Settings',
                icon: Icons.settings_outlined,
                onTap: () => shell.settingsCalls++,
              ),
            ],
            observer: NaviObserver(),
            navigatorKey: shell.navigator,
            pageBuilder: (_) => page ?? const SizedBox.expand(key: _contentKey),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return shell;
}

/// Isolated workspace for keyboard traversal. No chrome scope, so the local
/// toolbar contains only the switch (the command center needs `chrome`), which
/// keeps Tab order deterministic: switch -> preview Search -> Escape.
class _KeyboardShell {
  _KeyboardShell(this.environment);

  final _Environment environment;
  WidgetTester get tester => environment.tester;
  Finder get preview => find.byKey(_previewKey);
  Finder get search => find.byKey(_previewSearchKey);

  Future<void> dispose() => environment.dispose();
}

Future<_KeyboardShell> _pumpKeyboardShell(
  WidgetTester tester, {
  bool expanded = false,
}) async {
  final environment = _Environment.begin(tester, expanded: expanded);
  final shell = _KeyboardShell(environment);
  addTearDown(shell.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: BookshelfWorkspace(
          navigation: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: TextButton.icon(
                  key: _previewSearchKey,
                  onPressed: _noop,
                  icon: const Icon(Icons.search),
                  label: const Text('Search'),
                ),
              ),
              const ListTile(title: Text('Favorites')),
            ],
          ),
          child: const SizedBox.expand(key: _contentKey),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return shell;
}

/// A mouse pointer parked away from the switch so `moveTo` delivers a real
/// `MouseRegion.onEnter` instead of starting inside the region.
Future<TestGesture> _mouse(WidgetTester tester) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: const Offset(1000, 700));
  addTearDown(gesture.removePointer);
  await tester.pump();
  return gesture;
}

bool _focusIsInside(WidgetTester tester, Finder ancestor) {
  final primary = FocusManager.instance.primaryFocus;
  final context = primary?.context;
  if (context is! Element) return false;
  final target = tester.element(ancestor);
  if (identical(context, target)) return true;
  var inside = false;
  context.visitAncestorElements((element) {
    if (identical(element, target)) {
      inside = true;
      return false;
    }
    return true;
  });
  return inside;
}

void main() {
  testWidgets(
    'hover preview shows after the debounce and hides after leaving the panel '
    'without shifting the content',
    (tester) async {
      final shell = await _pumpShell(tester, expanded: false);
      final before = shell.contentLeft;
      expect(shell.preview, findsNothing);

      final mouse = await _mouse(tester);
      await mouse.moveTo(_edgeHotZonePoint(tester));
      await tester.pump();
      // Entering the edge hot zone only starts the debounce; nothing renders
      // yet.
      expect(shell.preview, findsNothing);
      expect(shell.contentLeft, before);

      await tester.pump(AppMotion.fast);
      expect(shell.preview, findsOneWidget);
      expect(shell.contentLeft, before);

      // The pointer crosses into the panel: the preview stays and still does
      // not move the content.
      await mouse.moveTo(tester.getCenter(shell.preview));
      await tester.pump();
      expect(shell.preview, findsOneWidget);
      expect(shell.contentLeft, before);

      // Leaving the panel starts the hide delay; it closes after that delay.
      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      expect(shell.preview, findsOneWidget);
      await tester.pump(AppMotion.fast);
      expect(shell.preview, findsNothing);
      expect(shell.contentLeft, before);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'hovering the bookshelf switch does not reveal the preview or write the '
    'bookshelfExpanded preference while the edge hot zone does',
    (tester) async {
      final shell = await _pumpShell(tester, expanded: false);
      final before = appdata.implicitData['bookshelfExpanded'];
      expect(before, isFalse);
      // `saveSetting` is the only path that persists the preference, and it
      // writes implicitData.json. No file after hover is a zero-write proof.
      expect(shell.implicitFile.existsSync(), isFalse);

      final mouse = await _mouse(tester);
      await mouse.moveTo(tester.getCenter(shell.toggle));
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      expect(shell.preview, findsNothing);

      await mouse.moveTo(_edgeHotZonePoint(tester));
      await tester.pump(AppMotion.fast);
      expect(shell.preview, findsOneWidget);
      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      expect(shell.preview, findsNothing);

      expect(appdata.implicitData['bookshelfExpanded'], before);
      expect(shell.implicitFile.existsSync(), isFalse);

      // Control: clicking the switch is the real save path, proving the probe
      // above would have observed a write.
      await tester.tap(shell.toggle);
      await tester.pump();
      await settleSidebarWork(tester, () => appdata.writeImplicitData());
      expect(appdata.implicitData['bookshelfExpanded'], isTrue);
      expect(shell.implicitFile.existsSync(), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'entering the left edge shows the preview within 300 ms and leaves the '
    'collapsed preference untouched',
    (tester) async {
      final shell = await _pumpShell(tester, expanded: false);
      final before = shell.contentLeft;
      expect(shell.implicitFile.existsSync(), isFalse);

      final mouse = await _mouse(tester);
      await mouse.moveTo(_edgeHotZonePoint(tester));
      await tester.pump();
      // The pointer is inside the hot zone but the debounce has not fired.
      expect(shell.preview, findsNothing);

      // The spec bound is 300 ms; the debounce (`AppMotion.fast`) is shorter.
      await tester.pump(const Duration(milliseconds: 300));
      expect(shell.preview, findsOneWidget);
      expect(shell.contentLeft, before);

      // Re-reading the preference still reports the collapsed state.
      expect(appdata.implicitData['bookshelfExpanded'], isFalse);
      expect(shell.implicitFile.existsSync(), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'clicking the switch while the preview is open pins the sidebar and drops '
    'the floating panel',
    (tester) async {
      final shell = await _pumpShell(tester, expanded: false);
      final collapsedLeft = shell.contentLeft;

      final mouse = await _mouse(tester);
      await mouse.moveTo(_edgeHotZonePoint(tester));
      await tester.pump(AppMotion.fast);
      expect(shell.preview, findsOneWidget);

      await tester.tap(shell.toggle);
      await tester.pump();
      await settleSidebarWork(tester, () => appdata.writeImplicitData());

      // The pinned sidebar replaces the floating panel and writes the
      // preference through the real save path.
      expect(shell.preview, findsNothing);
      expect(appdata.implicitData['bookshelfExpanded'], isTrue);
      expect(shell.implicitFile.existsSync(), isTrue);
      // `design-spec.md` §2.3: pinning the sidebar is an `AppMotion.emphasized`
      // transition, so the workspace offset lands after it instead of on the
      // tap frame.
      expect(shell.contentLeft, collapsedLeft);
      await tester.pump(AppMotion.emphasized);
      expect(shell.contentLeft, greaterThan(collapsedLeft));

      // Pinned: the left edge no longer produces a floating preview.
      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      await mouse.moveTo(_edgeHotZonePoint(tester));
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      expect(shell.preview, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'hover preview survives the gap when the pointer enters the panel within '
    'the grace period',
    (tester) async {
      final shell = await _pumpShell(tester, expanded: false);
      final mouse = await _mouse(tester);
      await mouse.moveTo(_edgeHotZonePoint(tester));
      await tester.pump(AppMotion.fast);
      expect(shell.preview, findsOneWidget);

      // Leaving the edge starts the grace timer; entering the panel cancels
      // it before it fires.
      await mouse.moveTo(tester.getCenter(shell.preview));
      await tester.pump();
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      expect(shell.preview, findsOneWidget);

      // Once the pointer leaves the panel the grace period applies again and
      // the preview closes.
      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      expect(shell.preview, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'hover preview closes when the pointer leaves the edge and never enters '
    'the panel',
    (tester) async {
      final shell = await _pumpShell(tester, expanded: false);
      final mouse = await _mouse(tester);
      await mouse.moveTo(_edgeHotZonePoint(tester));
      await tester.pump(AppMotion.fast);
      expect(shell.preview, findsOneWidget);

      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      // Still inside the grace period.
      expect(shell.preview, findsOneWidget);
      await tester.pump(AppMotion.fast);
      expect(shell.preview, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'clicking Search, navigation or Settings inside the hover preview keeps '
    'the preview open while the pointer stays in the panel, then closes after '
    'the pointer leaves and the grace period elapses',
    (tester) async {
      final shell = await _pumpShell(tester, expanded: false);
      final mouse = await _mouse(tester);
      await mouse.moveTo(_edgeHotZonePoint(tester));
      await tester.pump(AppMotion.fast);
      expect(shell.preview, findsOneWidget);

      // Park the real pointer inside the panel before clicking, as a user
      // would after entering from the edge.
      await mouse.moveTo(tester.getCenter(shell.preview));
      await tester.pump();
      expect(shell.preview, findsOneWidget);

      final search = find.descendant(
        of: shell.preview,
        matching: find.byType(TextButton),
      );
      expect(search, findsOneWidget);
      await tester.tap(search);
      await tester.pump();
      expect(shell.searchCalls, 1);
      expect(shell.preview, findsOneWidget);

      // Switching a navigation item rebuilds the preview content; the panel
      // must stay mounted and visible.
      final explore = find.descendant(
        of: shell.preview,
        matching: find.text('Explore'),
      );
      expect(explore, findsOneWidget);
      await tester.tap(explore);
      await tester.pump();
      expect(tester.state<NaviPaneState>(find.byType(NaviPane)).currentPage, 1);
      expect(shell.preview, findsOneWidget);

      final settings = find.descendant(
        of: shell.preview,
        matching: find.text('Settings'),
      );
      expect(settings, findsOneWidget);
      await tester.tap(settings);
      await tester.pump();
      expect(shell.settingsCalls, 1);
      expect(shell.preview, findsOneWidget);

      // Leaving the panel still starts the existing grace timer.
      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      expect(shell.preview, findsOneWidget);
      await tester.pump(AppMotion.fast);
      expect(shell.preview, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'keyboard: Tab opens the preview on the switch, Tab enters it, Escape '
    'closes and returns focus to the switch',
    (tester) async {
      final shell = await _pumpKeyboardShell(tester);
      expect(shell.preview, findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'bookshelf toolbar toggle',
      );
      expect(shell.preview, findsOneWidget);
      // Focus entry is immediate and does not move focus into the panel.
      expect(_focusIsInside(tester, shell.preview), isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_focusIsInside(tester, shell.preview), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();
      expect(shell.preview, findsNothing);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'bookshelf toolbar toggle',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('compact layout never shows the hover preview', (tester) async {
    final shell = await _pumpShell(
      tester,
      expanded: false,
      size: const Size(600, 900),
    );
    final mouse = await _mouse(tester);
    await mouse.moveTo(_edgeHotZonePoint(tester));
    await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
    expect(shell.preview, findsNothing);
    // The compact overlay behaviour is unchanged: no scrim until the switch is
    // clicked.
    expect(find.byKey(const ValueKey('bookshelf-scrim')), findsNothing);

    // Clicking the switch still opens the compact overlay, and the edge hot
    // zone keeps producing no floating preview.
    await tester.tap(shell.toggle);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bookshelf-scrim')), findsOneWidget);
    expect(shell.preview, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pinned expanded bookshelf never shows the hover preview', (
    tester,
  ) async {
    final shell = await _pumpShell(tester, expanded: true);
    final mouse = await _mouse(tester);
    await mouse.moveTo(_edgeHotZonePoint(tester));
    await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
    expect(shell.preview, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('immersive reader never shows the hover preview', (tester) async {
    final shell = await _pumpShell(tester, expanded: false);
    shell.chrome.setReaderActions(
      const DesktopReaderActions(
        openSettings: _noop,
        openChapters: _noop,
        toggleThumbnails: _noop,
        immersive: true,
      ),
    );
    await tester.pump();

    final mouse = await _mouse(tester);
    await mouse.moveTo(_edgeHotZonePoint(tester));
    await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
    expect(shell.preview, findsNothing);

    // Keyboard focus on the switch is no exception while reading.
    final toggleButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.view_sidebar_outlined),
        matching: find.byType(IconButton),
      ),
    );
    toggleButton.focusNode!.requestFocus();
    await tester.pump();
    await tester.pump();
    expect(shell.preview, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'keyboard focus on the top-bar switch still opens the preview and Escape '
    'closes it and returns focus to the switch',
    (tester) async {
      final shell = await _pumpShell(tester, expanded: false);
      expect(shell.preview, findsNothing);

      final toggleButton = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.view_sidebar_outlined),
          matching: find.byType(IconButton),
        ),
      );
      toggleButton.focusNode!.requestFocus();
      await tester.pump();
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'bookshelf top bar toggle',
      );
      expect(shell.preview, findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();
      expect(shell.preview, findsNothing);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'bookshelf top bar toggle',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'hover preview stays open during a tab drag and closes after the grace '
    'period when released outside the panel',
    (tester) async {
      final shell = await _pumpShell(tester, expanded: false);
      final mouse = await _mouse(tester);
      await mouse.moveTo(_edgeHotZonePoint(tester));
      await tester.pump(AppMotion.fast);
      expect(shell.preview, findsOneWidget);
      await mouse.moveTo(tester.getCenter(shell.preview));
      await tester.pump();
      expect(shell.preview, findsOneWidget);

      // Drag starts in the panel; the pointer leaves the panel and the edge
      // hot zone, but the preview must stay visible for the whole drag.
      workspaceTabDragActive.value = true;
      await tester.pump();
      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump();
      expect(shell.preview, findsOneWidget);
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      expect(shell.preview, findsOneWidget);

      // Releasing outside starts the usual grace period, then hides.
      workspaceTabDragActive.value = false;
      await tester.pump();
      expect(shell.preview, findsOneWidget);
      await tester.pump(AppMotion.fast);
      expect(shell.preview, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'hover preview stays open when a tab drag ends with the pointer still in '
    'the panel',
    (tester) async {
      final shell = await _pumpShell(tester, expanded: false);
      final mouse = await _mouse(tester);
      await mouse.moveTo(_edgeHotZonePoint(tester));
      await tester.pump(AppMotion.fast);
      expect(shell.preview, findsOneWidget);
      await mouse.moveTo(tester.getCenter(shell.preview));
      await tester.pump();

      workspaceTabDragActive.value = true;
      await tester.pump();
      await mouse.moveTo(const Offset(1200, 700));
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      expect(shell.preview, findsOneWidget);

      // Back inside the panel before releasing: the preview stays open past
      // the grace period.
      await mouse.moveTo(tester.getCenter(shell.preview));
      await tester.pump();
      workspaceTabDragActive.value = false;
      await tester.pump();
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
      expect(shell.preview, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the preview ignores tab drag changes after it is disposed', (
    tester,
  ) async {
    final shell = await _pumpShell(tester, expanded: false);
    final mouse = await _mouse(tester);
    await mouse.moveTo(_edgeHotZonePoint(tester));
    await tester.pump(AppMotion.fast);
    expect(shell.preview, findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    workspaceTabDragActive.value = true;
    await tester.pump();
    workspaceTabDragActive.value = false;
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the edge hot zone does not intercept clicks or scrolling on the content',
    (tester) async {
      var taps = 0;
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);
      final shell = await _pumpShell(
        tester,
        expanded: false,
        page: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => taps++,
          child: ListView(
            controller: scrollController,
            children: const [SizedBox(height: 2000)],
          ),
        ),
      );
      final hotZone = find.byKey(const ValueKey('bookshelf-edge-hot-zone'));
      expect(hotZone, findsOneWidget);
      expect(AppSizes.sidebarEdgeHotZoneWidth, 16);
      expect(tester.getSize(hotZone).width, 16);

      final mouse = await _mouse(tester);
      await mouse.moveTo(_edgeHotZonePoint(tester));
      await tester.pump();

      // Still inside the debounce window, so no preview covers the content.
      expect(shell.preview, findsNothing);
      await tester.tapAt(_edgeHotZonePoint(tester));
      await tester.pump();
      expect(taps, 1);

      final before = scrollController.offset;
      await tester.dragFrom(_edgeHotZonePoint(tester), const Offset(0, -200));
      await tester.pump();
      expect(scrollController.offset, greaterThan(before));
      expect(tester.takeException(), isNull);
    },
  );
}
