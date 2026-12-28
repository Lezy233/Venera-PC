import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';
import 'package:venera_next/components/bookshelf_preview.dart';
import 'package:venera_next/components/bookshelf_workspace.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/desktop_top_bar.dart';
import 'package:venera_next/components/desktop_traffic_lights.dart';
import 'package:venera_next/components/floating_nav_scope.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/features/reader/top_bar.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;

const _clusterKey = DesktopFloatingNavCluster.clusterKey;
const _toggleKey = DesktopFloatingNavCluster.toggleKey;
const _backKey = DesktopFloatingNavCluster.backKey;
const _forwardKey = DesktopFloatingNavCluster.forwardKey;
const _refreshKey = DesktopFloatingNavCluster.refreshKey;
const _headerKey = ValueKey('desktop-sidebar-header');
const _previewKey = ValueKey('bookshelf-hover-preview');
const _contentKey = ValueKey('floating-nav-content');
const _probeKey = ValueKey('floating-nav-inset-probe');
const _panelProbeKey = ValueKey('floating-nav-panel-probe');

/// Folded side tab bar (`design-spec.md` §4, §7.1): the sidebar switch and the
/// history controls move into a floating capsule that overlays the content's
/// top-left corner, the content keeps its full height, page headers yield the
/// capsule's width through [FloatingNavScope], and the capsule steps aside the
/// moment any sidebar surface owns those controls.
void _noop() {}

/// A reader page with its tool row open, so the folded capsule can be checked
/// against [ReaderTopBar] (`design-spec.md` §4, §7.1).
Widget readerContent({required VoidCallback onBack}) => Column(
  children: [
    SizedBox(
      height: 56,
      child: ReaderTopBar(
        title: 'Book',
        chapterTitle: 'Chapter 1',
        actions: [
          IconButton(
            tooltip: 'Reader settings',
            icon: const Icon(Icons.settings),
            onPressed: _noop,
          ),
        ],
        onBack: onBack,
      ),
    ),
    const Expanded(child: SizedBox.expand(key: _contentKey)),
  ],
);

/// Reads the leading inset a page header would yield right now.
class _InsetProbe extends StatelessWidget {
  const _InsetProbe();

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.topStart,
    child: SizedBox(
      key: _probeKey,
      width: FloatingNavScope.headerLeadingInsetOf(context),
      height: AppSizes.hairline,
    ),
  );
}

/// Reads the top inset a nested panel steps its content below right now.
class _PanelInsetProbe extends StatelessWidget {
  const _PanelInsetProbe();

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.topStart,
    child: SizedBox(
      key: _panelProbeKey,
      width: AppSizes.hairline,
      height: FloatingNavScope.panelTopInsetOf(context),
    ),
  );
}

void main() {
  setUp(() {
    resetBookshelfPreview();
    workspaceTabDragActive.value = false;
    workspaceTabPointerOver.value = false;
  });

  tearDown(resetBookshelfPreview);

  Future<_Harness> pumpWorkspace(
    WidgetTester tester, {
    bool expanded = false,
    bool sideTabBar = true,
    bool canGoBack = true,
    bool canForward = true,
    bool immersive = false,
    bool providesPageBack = false,
    Widget? content,
    Size size = const Size(1200, 900),
  }) async {
    final root = Directory.systemTemp.createTempSync('floating-nav-');
    final previousImplicit = Map<String, dynamic>.of(appdata.implicitData);
    final previousLanguage = appdata.settings['language'];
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
    final chrome = DesktopChromeController();
    final harness = _Harness(chrome);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      DesktopTrafficLights.channel,
      (call) async {
        harness.nativeCalls.add(call);
        return null;
      },
    );
    chrome.bindGlobalActions(
      openSettings: _noop,
      openSearch: _noop,
      navigate: (_) {},
      back: () => harness.backCalls++,
    );
    chrome.setWorkspaceActions(
      DesktopWorkspaceActions(
        newTab: _noop,
        closeTab: _noop,
        nextTab: _noop,
        previousTab: _noop,
        back: _noop,
        forward: () => harness.forwardCalls++,
      ),
    );
    chrome.setNavigationAvailability(
      canGoBack: canGoBack,
      canForward: canForward,
    );
    chrome.setSideTabBar(sideTabBar);
    if (immersive) {
      DesktopChromeScope.setReaderActions(
        chrome,
        const DesktopReaderActions(
          openSettings: _noop,
          openChapters: _noop,
          toggleThumbnails: _noop,
          immersive: true,
        ),
      );
    }
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await settleSidebarWork(tester, () => appdata.writeImplicitData());
      resetBookshelfPreview();
      chrome.dispose();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('window_manager'),
        null,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        DesktopTrafficLights.channel,
        null,
      );
      appdata.settings['language'] = previousLanguage;
      appdata.implicitData = previousImplicit;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      root.deleteSync(recursive: true);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: DesktopChromeScope(
          controller: chrome,
          providesPageBack: providesPageBack,
          child: Scaffold(
            body: BookshelfWorkspace(
              showToolbar: false,
              navigation: const Padding(
                padding: EdgeInsets.all(AppSpacing.sm),
                child: Text('Navigation'),
              ),
              child: Material(
                child:
                    content ??
                    const Stack(
                      fit: StackFit.expand,
                      children: [
                        SizedBox.expand(key: _contentKey),
                        _InsetProbe(),
                      ],
                    ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return harness;
  }

  double contentTop(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(_contentKey)).dy;

  Finder headerControl(Key key) =>
      find.descendant(of: find.byKey(_headerKey), matching: find.byKey(key));

  for (final platform in const [TargetPlatform.macOS, TargetPlatform.linux]) {
    testWidgets(
      '${platform.name} folded side tab bar keeps the switch, back, forward '
      'and refresh in a floating capsule that overlays the content',
      (tester) async {
        final harness = await pumpWorkspace(tester);

        expect(find.byKey(_headerKey), findsNothing);
        expect(find.byKey(_clusterKey), findsOneWidget);
        // The folded capsule carries no traffic lights or native slot.
        expect(
          find.byKey(
            const ValueKey(
              'sidebar-traffic-lights-'
              'slot',
            ),
          ),
          findsNothing,
        );
        expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
        // Folded capsule: native hidden and overlay cleared (macOS bridge).
        if (platform == TargetPlatform.macOS) {
          expect(harness.nativeCalls, isNotEmpty);
          expect(harness.nativeCalls.map((c) => c.method).toSet(), {
            'setTrafficLightsState',
          });
          expect(harness.nativeCalls.last.arguments, {
            'visible': false,
            'centers': null,
          });
        }
        expect(find.byKey(_toggleKey), findsOneWidget);
        expect(find.byKey(_backKey), findsOneWidget);
        expect(find.byKey(_forwardKey), findsOneWidget);
        expect(find.byKey(_refreshKey), findsOneWidget);
        // Exactly one copy of each control exists while folded.
        expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.byTooltip('Go forward'), findsOneWidget);
        expect(find.byTooltip('Refresh'), findsOneWidget);

        // Pill geometry and surface (`design-spec.md` §4).
        final cube = tester.getRect(find.byKey(_clusterKey));
        expect(cube.left, AppSpacing.sm);
        expect(cube.top, AppSpacing.sm);
        expect(cube.height, AppSizes.floatingNavHeight);
        expect(cube.width, AppSizes.floatingNavWidth);
        expect(cube.width, 4 * AppSizes.navControlWidth + AppSpacing.xs * 2);
        expect(AppSizes.floatingNavWidth, 168);

        // All four controls share one 40×36 hit target and one center line.
        final controls = [
          find.byKey(_toggleKey),
          find.byKey(_backKey),
          find.byKey(_forwardKey),
          find.byKey(_refreshKey),
        ];
        for (final control in controls) {
          expect(
            tester.getSize(control),
            const Size(AppSizes.navControlWidth, AppSizes.floatingNavHeight),
          );
          expect(tester.getCenter(control).dy, cube.center.dy);
        }
        expect(
          tester.getCenter(find.byKey(_toggleKey)).dy,
          tester.getCenter(find.byKey(_backKey)).dy,
        );
        expect(
          tester.getCenter(find.byKey(_toggleKey)).dy,
          tester.getCenter(find.byKey(_forwardKey)).dy,
        );
        expect(
          tester.getCenter(find.byKey(_toggleKey)).dy,
          tester.getCenter(find.byKey(_refreshKey)).dy,
        );
        final scheme = Theme.of(
          tester.element(find.byKey(_clusterKey)),
        ).colorScheme;
        final decoration =
            tester.widget<DecoratedBox>(find.byKey(_clusterKey)).decoration
                as ShapeDecoration;
        expect(decoration.color, scheme.contentSurfaceHigh);
        // Superellipse capsule: the pill radius is unchanged
        // (`design-spec.md` §1, §2.2).
        expect(decoration.shape, isA<RoundedSuperellipseBorder>());
        expect(
          (decoration.shape as RoundedSuperellipseBorder).borderRadius,
          BorderRadius.circular(AppRadius.pill),
        );
        expect(
          (decoration.shape as RoundedSuperellipseBorder).side,
          BorderSide(color: scheme.shellBorder, width: AppSizes.hairline),
        );
        expect(decoration.shadows, AppShadows.floating(scheme));

        // The capsule is an overlay: the content keeps its full height and
        // starts at the very top, while page headers yield the capsule's
        // width on their leading side (`design-spec.md` §4, §7.1).
        expect(contentTop(tester), 0);
        expect(tester.getSize(find.byKey(_contentKey)).height, 900);
        expect(cube.right, AppSpacing.sm + AppSizes.floatingNavWidth);
        expect(cube.bottom, AppSpacing.sm + AppSizes.floatingNavHeight);
        expect(
          tester.getSize(find.byKey(_probeKey)).width,
          AppSizes.floatingNavLeadingInset,
        );
        expect(AppSizes.floatingNavLeadingInset, 176);
        expect(
          tester
              .widget<FloatingNavScope>(
                find.ancestor(
                  of: find.byKey(_contentKey),
                  matching: find.byType(FloatingNavScope),
                ),
              )
              .visible,
          isTrue,
        );

        // Expanding hands the controls back to the sidebar header.
        await tester.tap(find.byKey(_toggleKey));
        await tester.pumpAndSettle();
        expect(find.byKey(_clusterKey), findsNothing);
        expect(find.byKey(_headerKey), findsOneWidget);
        // macOS draws self-drawn dots inside the sidebar header; Linux keeps
        // the header free of dots, and neither renders the native slot.
        expect(
          find.byType(DesktopSidebarTrafficLights),
          platform == TargetPlatform.macOS ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(
            const ValueKey(
              'sidebar-traffic-lights-'
              'slot',
            ),
          ),
          findsNothing,
        );
        expect(
          headerControl(const ValueKey('sidebar-header-toggle')),
          findsOneWidget,
        );
        expect(
          headerControl(const ValueKey('sidebar-header-back')),
          findsOneWidget,
        );
        expect(
          headerControl(const ValueKey('sidebar-header-forward')),
          findsOneWidget,
        );
        expect(
          headerControl(const ValueKey('sidebar-header-refresh')),
          findsOneWidget,
        );
        expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.byTooltip('Go forward'), findsOneWidget);
        expect(find.byTooltip('Refresh'), findsOneWidget);
        expect(contentTop(tester), 0);
        expect(tester.getSize(find.byKey(_probeKey)).width, 0);

        // Collapsing again brings the capsule back over the content.
        await tester.tap(
          headerControl(const ValueKey('sidebar-header-toggle')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(_clusterKey), findsOneWidget);
        expect(find.byKey(_headerKey), findsNothing);
        expect(
          find.byKey(
            const ValueKey(
              'sidebar-traffic-lights-'
              'slot',
            ),
          ),
          findsNothing,
        );
        expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
        expect(contentTop(tester), 0);
        expect(
          tester.getSize(find.byKey(_probeKey)).width,
          AppSizes.floatingNavLeadingInset,
        );
        expect(harness.chrome.bookshelfExpanded, isFalse);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets('the floating capsule drives chrome back and forward', (
    tester,
  ) async {
    final harness = await pumpWorkspace(tester);
    expect(harness.backCalls, 0);
    expect(harness.forwardCalls, 0);

    await tester.tap(find.byKey(_backKey));
    await tester.pumpAndSettle();
    expect(harness.backCalls, 1);
    expect(harness.forwardCalls, 0);

    await tester.tap(find.byKey(_forwardKey));
    await tester.pumpAndSettle();
    expect(harness.backCalls, 1);
    expect(harness.forwardCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back and forward stay mounted and disabled at their bounds', (
    tester,
  ) async {
    await pumpWorkspace(tester, canGoBack: false, canForward: false);
    final scheme = Theme.of(
      tester.element(find.byKey(_clusterKey)),
    ).colorScheme;

    // Both controls keep their slot instead of disappearing.
    expect(find.byKey(_backKey), findsOneWidget);
    expect(find.byKey(_forwardKey), findsOneWidget);
    final back = tester.widget<IconButton>(find.byKey(_backKey));
    final forward = tester.widget<IconButton>(find.byKey(_forwardKey));
    expect(back.onPressed, isNull);
    expect(forward.onPressed, isNull);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.arrow_back)).color,
      scheme.disabledForeground,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.arrow_forward)).color,
      scheme.disabledForeground,
    );
    // The refresh control keeps its slot too while no page registers a
    // refresh handler (`design-spec.md` §4).
    expect(find.byKey(_refreshKey), findsOneWidget);
    final refresh = tester.widget<IconButton>(find.byKey(_refreshKey));
    expect(refresh.onPressed, isNull);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.refresh)).color,
      scheme.disabledForeground,
    );
    expect(
      tester.getSize(find.byKey(_refreshKey)),
      const Size(AppSizes.navControlWidth, AppSizes.floatingNavHeight),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the refresh control fires its host callback only while '
      'enabled', (tester) async {
    var refreshes = 0;
    final chrome = DesktopChromeController()
      ..setBookshelf(toggle: _noop, expanded: true)
      ..setNavigationAvailability(canGoBack: true, canForward: true);
    addTearDown(chrome.dispose);

    Future<void> pump({required bool enabled}) => tester.pumpWidget(
      DesktopChromeScope(
        controller: chrome,
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                height: AppSizes.floatingNavHeight,
                child: DesktopWorkspaceNavControls(
                  onRefresh: enabled ? () => refreshes++ : null,
                  refreshEnabled: enabled,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    IconButton refreshButton() => tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.refresh),
        matching: find.byType(IconButton),
      ),
    );

    await pump(enabled: false);
    final scheme = Theme.of(
      tester.element(find.byTooltip('Refresh')),
    ).colorScheme;
    expect(refreshButton().onPressed, isNull);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.refresh)).color,
      scheme.disabledForeground,
    );
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pump();
    expect(refreshes, 0);

    await pump(enabled: true);
    expect(refreshButton().onPressed, isNotNull);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.refresh)).color,
      isNot(scheme.disabledForeground),
    );
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pump();
    expect(refreshes, 1);

    // Keyboard focus reaches the refresh control and Enter triggers it.
    final refreshFocus = Focus.of(tester.element(find.byIcon(Icons.refresh)));
    refreshFocus.requestFocus();
    await tester.pump();
    expect(refreshFocus.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(refreshes, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the folded capsule refreshes the active page through the chrome',
    (tester) async {
      final harness = await pumpWorkspace(tester);
      expect(find.byKey(_clusterKey), findsOneWidget);
      // No page has registered a reload handler yet.
      expect(
        tester.widget<IconButton>(find.byKey(_refreshKey)).onPressed,
        isNull,
      );

      var refreshes = 0;
      harness.chrome.setRefresh(refresh: () => refreshes++, canRefresh: true);
      await tester.pumpAndSettle();
      expect(find.byKey(_refreshKey), findsOneWidget);
      expect(
        tester.widget<IconButton>(find.byKey(_refreshKey)).onPressed,
        isNotNull,
      );

      await tester.tap(find.byKey(_refreshKey));
      await tester.pumpAndSettle();
      expect(refreshes, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the sidebar header refreshes the active page through the chrome',
    (tester) async {
      final harness = await pumpWorkspace(tester, expanded: true);
      expect(find.byKey(_headerKey), findsOneWidget);
      final refresh = headerControl(const ValueKey('sidebar-header-refresh'));
      expect(tester.widget<IconButton>(refresh).onPressed, isNull);

      var refreshes = 0;
      harness.chrome.setRefresh(refresh: () => refreshes++, canRefresh: true);
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(refresh).onPressed, isNotNull);

      await tester.tap(refresh);
      await tester.pumpAndSettle();
      expect(refreshes, 1);

      // A running refresh disables the control in the header too.
      harness.chrome.setRefresh(refresh: () => refreshes++, canRefresh: false);
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(refresh).onPressed, isNull);
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      expect(refreshes, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the hover preview owns the controls and removes the capsule', (
    tester,
  ) async {
    await pumpWorkspace(tester);
    expect(find.byKey(_clusterKey), findsOneWidget);
    expect(contentTop(tester), 0);
    expect(
      tester.getSize(find.byKey(_probeKey)).width,
      AppSizes.floatingNavLeadingInset,
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(1100, 700));
    await tester.pump();
    final hotZone = tester.getRect(
      find.byKey(const ValueKey('bookshelf-edge-hot-zone')),
    );
    await mouse.moveTo(Offset(hotZone.left + hotZone.width * 0.75, 450));
    await tester.pump();
    await tester.pump(AppMotion.fast);
    await tester.pumpAndSettle();

    expect(find.byKey(_previewKey), findsOneWidget);
    // The preview's own header carries the controls; the capsule is gone and
    // the header inset returns to zero.
    expect(find.byKey(_clusterKey), findsNothing);
    expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byTooltip('Go forward'), findsOneWidget);
    expect(find.byTooltip('Refresh'), findsOneWidget);
    await tester.pump(AppMotion.normal);
    expect(contentTop(tester), 0);
    expect(tester.getSize(find.byKey(_probeKey)).width, 0);

    // Leaving closes the preview and hands the capsule back.
    await mouse.moveTo(const Offset(1100, 700));
    await tester.pump();
    await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
    await tester.pumpAndSettle();
    expect(find.byKey(_previewKey), findsNothing);
    expect(find.byKey(_clusterKey), findsOneWidget);
    await tester.pump(AppMotion.normal);
    expect(contentTop(tester), 0);
    expect(
      tester.getSize(find.byKey(_probeKey)).width,
      AppSizes.floatingNavLeadingInset,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('immersive reading shows neither the capsule nor the inset', (
    tester,
  ) async {
    final harness = await pumpWorkspace(tester, immersive: true);
    expect(find.byKey(_clusterKey), findsNothing);
    expect(find.byKey(_headerKey), findsNothing);
    expect(find.byTooltip('Toggle bookshelf'), findsNothing);
    expect(contentTop(tester), 0);
    expect(tester.getSize(find.byKey(_probeKey)).width, 0);

    // Leaving immersive restores the folded shell's capsule.
    DesktopChromeScope.setReaderActions(harness.chrome, null);
    await tester.pumpAndSettle();
    expect(find.byKey(_clusterKey), findsOneWidget);
    expect(contentTop(tester), 0);
    expect(
      tester.getSize(find.byKey(_probeKey)).width,
      AppSizes.floatingNavLeadingInset,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('folded side tab bar leaves the capsule as the reader back and '
      'shares its row with the reader tool bar', (tester) async {
    var exits = 0;
    final harness = await pumpWorkspace(
      tester,
      providesPageBack: true,
      content: readerContent(onBack: () => exits++),
    );
    final cube = tester.getRect(find.byKey(_clusterKey));
    final top = find.byType(ReaderTopBar);
    expect(top, findsOneWidget);

    // Only the capsule carries a back control; the reader tool row has none.
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(_backKey),
        matching: find.byTooltip('Back'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: top, matching: find.byType(BackButton)),
      findsNothing,
    );
    expect(
      find.descendant(of: top, matching: find.byTooltip('Back')),
      findsNothing,
    );
    // The tool row's blank band is a window-drag layer even while the capsule
    // shares its row (`design-spec.md` §4, §7.1).
    expect(
      find.descendant(
        of: top,
        matching: find.byKey(FloatingNavScope.headerDragAreaKey),
      ),
      findsOneWidget,
    );

    // The tool row yields the capsule inset, so its title starts at the
    // capsule's trailing edge while the trailing tools keep the same row.
    final yielded = tester
        .renderObject<RenderFloatingNavLeadingYield>(
          find.descendant(
            of: top,
            matching: find.byType(FloatingNavLeadingYield),
          ),
        )
        .yieldedWidth;
    expect(yielded, AppSizes.floatingNavLeadingInset);
    expect(AppSizes.floatingNavLeadingInset, 176);
    final title = tester.getRect(find.text('Book'));
    final chapter = tester.getRect(find.text('Chapter 1'));
    final settings = tester.getRect(find.byIcon(Icons.settings));
    expect(title.left, greaterThanOrEqualTo(cube.right));
    expect(chapter.left, greaterThanOrEqualTo(cube.right));
    expect(
      title.left,
      greaterThanOrEqualTo(AppSpacing.sm + AppSizes.floatingNavLeadingInset),
    );
    expect(settings.left, greaterThan(title.left));
    expect(settings.left, greaterThan(chapter.left));
    for (final rect in [title, chapter, settings]) {
      expect(rect.center.dy, greaterThan(cube.top));
      expect(rect.center.dy, lessThan(cube.bottom));
    }
    expect(exits, 0);
    expect(tester.takeException(), isNull);

    // Expanding the sidebar hands back to the sidebar header: the capsule
    // leaves, the yield returns to zero and the reader still adds no second
    // back button.
    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_clusterKey), findsNothing);
    expect(find.byKey(_headerKey), findsOneWidget);
    expect(
      headerControl(const ValueKey('sidebar-header-back')),
      findsOneWidget,
    );
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(
      find.descendant(of: top, matching: find.byType(BackButton)),
      findsNothing,
    );
    expect(
      tester
          .renderObject<RenderFloatingNavLeadingYield>(
            find.descendant(
              of: top,
              matching: find.byType(FloatingNavLeadingYield),
            ),
          )
          .yieldedWidth,
      0,
    );
    expect(harness.backCalls, 0);
    expect(exits, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('immersive reading hides the capsule and leaves the reader its '
      'own back button', (tester) async {
    var exits = 0;
    await pumpWorkspace(
      tester,
      providesPageBack: true,
      immersive: true,
      content: readerContent(onBack: () => exits++),
    );
    final top = find.byType(ReaderTopBar);
    expect(top, findsOneWidget);
    expect(find.byKey(_clusterKey), findsNothing);
    expect(find.byKey(_headerKey), findsNothing);
    expect(find.byTooltip('Toggle bookshelf'), findsNothing);

    // The shell hides every surface that owns page back during immersive
    // reading, so the reader keeps its own control and yields nothing.
    expect(
      find.descendant(of: top, matching: find.byType(BackButton)),
      findsOneWidget,
    );
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(
      tester
          .renderObject<RenderFloatingNavLeadingYield>(
            find.descendant(
              of: top,
              matching: find.byType(FloatingNavLeadingYield),
            ),
          )
          .yieldedWidth,
      0,
    );
    await tester.tap(
      find.descendant(of: top, matching: find.byType(BackButton)),
    );
    await tester.pump();
    expect(exits, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a pane that starts past the capsule yields only its overlap', (
    tester,
  ) async {
    // The capsule covers `[0, 176]` of the content's leading edge, so a pane
    // further right yields the rest of that band and nothing more
    // (`design-spec.md` §4).
    for (final (offset, inset) in <(double, double)>[
      (0, AppSizes.floatingNavLeadingInset),
      (
        AppSizes.floatingNavLeadingInset / 2,
        AppSizes.floatingNavLeadingInset / 2,
      ),
      (AppSizes.settingsSidebarWidth, 0),
    ]) {
      await pumpWorkspace(
        tester,
        content: Stack(
          fit: StackFit.expand,
          children: [
            const SizedBox.expand(key: _contentKey),
            Positioned(
              left: offset,
              top: 0,
              bottom: 0,
              right: 0,
              child: FloatingNavHorizontalOffset(
                offset: offset,
                child: const _InsetProbe(),
              ),
            ),
          ],
        ),
      );
      expect(
        tester.getSize(find.byKey(_probeKey)).width,
        inset,
        reason: 'offset $offset',
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the folded capsule publishes a panel top inset that clears it '
      'again when the sidebar expands', (tester) async {
    await pumpWorkspace(
      tester,
      content: const Stack(
        fit: StackFit.expand,
        children: [
          SizedBox.expand(key: _contentKey),
          _PanelInsetProbe(),
        ],
      ),
    );
    // Nested panels (settings column, favorites folder bar) step their content
    // below the capsule band while it overlays the content.
    final inset = tester.getSize(find.byKey(_panelProbeKey)).height;
    expect(inset, AppSizes.floatingNavHeight + AppSpacing.sm * 2);
    expect(inset, 52);

    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_clusterKey), findsNothing);
    expect(tester.getSize(find.byKey(_panelProbeKey)).height, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact folded side tab bar keeps the capsule until the '
      'overlay sidebar opens', (tester) async {
    await pumpWorkspace(tester, size: const Size(600, 900));
    expect(find.byKey(_clusterKey), findsOneWidget);
    expect(contentTop(tester), 0);
    expect(
      tester.getSize(find.byKey(_probeKey)).width,
      AppSizes.floatingNavLeadingInset,
    );

    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_clusterKey), findsNothing);
    expect(find.byKey(const ValueKey('bookshelf-scrim')), findsOneWidget);
    expect(find.byKey(_headerKey), findsOneWidget);
    expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
    expect(contentTop(tester), 0);
    expect(tester.getSize(find.byKey(_probeKey)).width, 0);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(_clusterKey), findsOneWidget);
    expect(find.byKey(_headerKey), findsNothing);
    expect(contentTop(tester), 0);
    expect(
      tester.getSize(find.byKey(_probeKey)).width,
      AppSizes.floatingNavLeadingInset,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the merged workspace top bar form never adds a capsule', (
    tester,
  ) async {
    // Non-side tab bar shells keep the switch and history controls in the
    // merged workspace row; the content keeps its full height and no header
    // inset.
    await pumpWorkspace(tester, sideTabBar: false);
    expect(find.byKey(_clusterKey), findsNothing);
    expect(contentTop(tester), 0);
    expect(tester.getSize(find.byKey(_probeKey)).width, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Windows side tab bar keeps the top bar and never adds a capsule',
    (tester) async {
      await pumpWorkspace(tester, expanded: false);
      expect(find.byKey(_clusterKey), findsNothing);
      expect(contentTop(tester), 0);
      expect(tester.getSize(find.byKey(_probeKey)).width, 0);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('the capsule blank area drags the window while its controls '
      'keep priority', (tester) async {
    await pumpWorkspace(tester);
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (call) async {
        calls.add(call.method);
        return false;
      },
    );
    final dragArea = find.byKey(FloatingNavScope.capsuleDragAreaKey);
    expect(dragArea, findsOneWidget);
    expect(
      find.descendant(of: find.byKey(_clusterKey), matching: dragArea),
      findsOneWidget,
    );

    // The capsule's own padding (between the edge and the first control) is a
    // drag region; the controls above it still win their own gestures.
    final capsule = tester.getRect(find.byKey(_clusterKey));
    await tester.dragFrom(
      Offset(capsule.left + 1, capsule.center.dy),
      const Offset(-120, 0),
    );
    await tester.pumpAndSettle();
    expect(calls, contains('startDragging'));

    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_clusterKey), findsNothing);
    expect(find.byKey(_headerKey), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _Harness {
  _Harness(this.chrome);

  final DesktopChromeController chrome;
  final List<MethodCall> nativeCalls = [];
  int backCalls = 0;
  int forwardCalls = 0;
}
