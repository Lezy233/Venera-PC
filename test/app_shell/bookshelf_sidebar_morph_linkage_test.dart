import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/bookshelf_preview.dart';
import 'package:venera_next/components/bookshelf_workspace.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/desktop_top_bar.dart';
import 'package:venera_next/components/desktop_traffic_lights.dart';
import 'package:venera_next/components/floating_nav_scope.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;

const _panelKey = ValueKey('bookshelf-sidebar-panel');
const _headerKey = ValueKey('desktop-sidebar-header');
const _headerToggleKey = ValueKey('sidebar-header-toggle');
const _clusterKey = DesktopFloatingNavCluster.clusterKey;
const _clusterToggleKey = DesktopFloatingNavCluster.toggleKey;
const _morphPanelKey = BookshelfWorkspace.morphPanelKey;
const _morphToggleKey = BookshelfWorkspace.morphToggleKey;
const _morphBackKey = BookshelfWorkspace.morphBackKey;
const _morphForwardKey = BookshelfWorkspace.morphForwardKey;
const _morphRefreshKey = BookshelfWorkspace.morphRefreshKey;
const _previewKey = ValueKey('bookshelf-hover-preview');
const _contentKey = ValueKey('linkage-content');
const _insetProbeKey = ValueKey('linkage-inset-probe');
const _panelInsetProbeKey = ValueKey('linkage-panel-inset-probe');
const _navItemKey = ValueKey('linkage-nav-item');
const _morphTrafficLightsKey = BookshelfWorkspace.morphTrafficLightsKey;

class _LinkageHarness {
  _LinkageHarness(this.chrome, this.nativeCalls);

  final DesktopChromeController chrome;
  final List<MethodCall> nativeCalls;
  void Function(bool value)? onDisableAnimations;

  void setDisableAnimations(bool value) => onDisableAnimations?.call(value);

  Object? get lastNativeState =>
      nativeCalls.isEmpty ? null : nativeCalls.last.arguments;

  int get nativeCallCount => nativeCalls.length;
}

void _noop() {}

Map<String, Object?> nativeStateArgs(bool visible, List<Offset>? centers) => {
  'visible': visible,
  'centers': centers == null
      ? null
      : [
          for (final c in centers) {'x': c.dx, 'y': c.dy},
        ],
};

/// Page content with a dependent header row (leading yield) and a nested panel
/// top-inset probe. Reads the scope through `dependOnInheritedWidget` so it
/// rebuilds on morph progress ticks without being the workspace `child` itself.
Widget _headerAvoidanceContent() => Material(
  child: Stack(
    fit: StackFit.expand,
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 56,
            child: Builder(
              builder: (context) => FloatingNavLeadingYield(
                key: FloatingNavScope.headerInsetKey,
                inset: FloatingNavScope.headerLeadingInsetOf(context),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          const Expanded(child: SizedBox.expand(key: _contentKey)),
        ],
      ),
      Positioned(
        left: 0,
        top: 0,
        child: Align(
          alignment: Alignment.topLeft,
          child: Builder(
            builder: (context) => SizedBox(
              key: _insetProbeKey,
              width: FloatingNavScope.headerLeadingInsetOf(context),
              height: AppSizes.hairline,
            ),
          ),
        ),
      ),
      Positioned(
        left: 0,
        top: 60,
        child: Builder(
          builder: (context) => SizedBox(
            key: _panelInsetProbeKey,
            width: AppSizes.hairline,
            height: FloatingNavScope.panelTopInsetOf(context),
          ),
        ),
      ),
    ],
  ),
);

void main() {
  late Directory root;
  late Map<String, dynamic> previousImplicit;
  late dynamic previousLanguage;

  setUp(() {
    root = Directory.systemTemp.createTempSync('morph-linkage-');
    previousImplicit = Map<String, dynamic>.of(appdata.implicitData);
    previousLanguage = appdata.settings['language'];
    App.dataPath = root.path;
    appdata.settings['language'] = 'en-US';
    resetBookshelfPreview();
    DesktopTrafficLights.hovered.value = false;
  });

  tearDown(() {
    resetBookshelfPreview();
    DesktopTrafficLights.hovered.value = false;
  });

  Future<_LinkageHarness> pumpShell(
    WidgetTester tester, {
    bool expanded = true,
    bool disableAnimations = false,
    bool sideTabBar = true,
    Size size = const Size(1400, 900),
    int Function()? onChildBuild,
    Widget? content,
    bool canGoBack = false,
    bool canForward = true,
    bool canRefresh = true,
    VoidCallback? onBack,
    VoidCallback? onForward,
    VoidCallback? onRefresh,
  }) async {
    appdata.implicitData
      ..clear()
      ..['bookshelfExpanded'] = expanded;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    final nativeCalls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (_) async => false,
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      DesktopTrafficLights.channel,
      (call) async {
        nativeCalls.add(call);
        return null;
      },
    );

    final chrome = DesktopChromeController()..setSideTabBar(sideTabBar);
    chrome.bindGlobalActions(
      openSettings: _noop,
      openSearch: _noop,
      navigate: (_) {},
      back: onBack ?? _noop,
    );
    chrome.setWorkspaceActions(
      DesktopWorkspaceActions(
        newTab: _noop,
        closeTab: _noop,
        nextTab: _noop,
        previousTab: _noop,
        back: onBack ?? _noop,
        forward: onForward ?? _noop,
      ),
    );
    chrome.setNavigationAvailability(
      canGoBack: canGoBack,
      canForward: canForward,
    );
    chrome.setRefresh(refresh: onRefresh ?? _noop, canRefresh: canRefresh);

    final harness = _LinkageHarness(chrome, nativeCalls);
    var disableMotion = disableAnimations;
    late StateSetter harnessSetState;

    Widget buildApp(BuildContext context) => DesktopChromeScope(
      controller: chrome,
      providesPageBack: true,
      child: MaterialApp(
        theme: ThemeData(brightness: Brightness.light),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: disableMotion),
            child: BookshelfWorkspace(
              showToolbar: false,
              navigation: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 48,
                    child: TextButton(
                      key: _navItemKey,
                      onPressed: () {},
                      child: const Text('Navigation item'),
                    ),
                  ),
                  const Expanded(child: SizedBox.shrink()),
                ],
              ),
              child:
                  content ??
                  (onChildBuild == null
                      ? _headerAvoidanceContent()
                      : Builder(
                          builder: (_) {
                            onChildBuild();
                            return _headerAvoidanceContent();
                          },
                        )),
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(
      Builder(
        builder: (context) => StatefulBuilder(
          builder: (context, setState) {
            harnessSetState = setState;
            return buildApp(context);
          },
        ),
      ),
    );
    harness.onDisableAnimations = (value) {
      disableMotion = value;
      harnessSetState(() {});
    };
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await settleSidebarWork(tester, () => appdata.writeImplicitData());
      resetBookshelfPreview();
      DesktopTrafficLights.hovered.value = false;
      chrome.dispose();
      appdata.implicitData = previousImplicit;
      appdata.settings['language'] = previousLanguage;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('window_manager'),
        null,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        DesktopTrafficLights.channel,
        null,
      );
      root.deleteSync(recursive: true);
    });

    await tester.pumpAndSettle();
    return harness;
  }

  double leadingInset(WidgetTester tester) =>
      tester.getSize(find.byKey(_insetProbeKey)).width;

  double panelTopInset(WidgetTester tester) =>
      tester.getSize(find.byKey(_panelInsetProbeKey)).height;

  double yieldedWidth(WidgetTester tester) => tester
      .renderObject<RenderFloatingNavLeadingYield>(
        find.byKey(FloatingNavScope.headerInsetKey),
      )
      .yieldedWidth;

  FloatingNavScope navScope(WidgetTester tester) =>
      tester.widget<FloatingNavScope>(
        find.ancestor(
          of: find.byKey(_contentKey),
          matching: find.byType(FloatingNavScope),
        ),
      );

  Rect morphRect(WidgetTester tester) =>
      tester.getRect(find.byKey(_morphPanelKey));

  double dotsOpacity(WidgetTester tester) =>
      tester.widget<Opacity>(find.byKey(_morphTrafficLightsKey)).opacity;

  group('FloatingNavScope progress linkage during sidebar morph', () {
    testWidgets('header leading and panel top insets interpolate 0 -> 176 / 52 '
        'continuously with no handoff jump and no child rebuild', (
      tester,
    ) async {
      var childBuilds = 0;
      await pumpShell(
        tester,
        expanded: true,
        content: Builder(
          builder: (context) {
            // Counts builds of the widget instance passed as `child`.
            childBuilds++;
            return _headerAvoidanceContent();
          },
        ),
      );
      // Note: `content` above is a fresh Builder per pumpShell only; during
      // morph the exact same instance must not rebuild.
      expect(childBuilds, 1);
      expect(leadingInset(tester), 0);
      expect(panelTopInset(tester), 0);
      expect(navScope(tester).visible, isFalse);
      expect(navScope(tester).capsuleProgress, 0);

      // Collapse: t = 0.
      await tester.tap(find.byKey(_headerToggleKey));
      await tester.pump();
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      expect(leadingInset(tester), 0);
      expect(panelTopInset(tester), 0);
      expect(navScope(tester).visible, isFalse);
      expect(navScope(tester).capsuleProgress, 0);

      // Collapse mid-flight sample (t = 0.2 -> easeOutCubic reveal 0.488).
      await tester.pump(AppMotion.emphasized * 0.2);
      final midReveal = 1 - Curves.easeOutCubic.transform(0.2);
      final expectedMidInset =
          AppSizes.floatingNavLeadingInset * (1 - midReveal);
      expect(leadingInset(tester), closeTo(expectedMidInset, 1e-4));
      expect(panelTopInset(tester), closeTo(52 * (1 - midReveal), 1e-4));
      expect(yieldedWidth(tester), closeTo(expectedMidInset, 1e-4));
      expect(leadingInset(tester), greaterThan(0));
      expect(leadingInset(tester), lessThan(176));
      expect(navScope(tester).visible, isFalse);
      expect(childBuilds, 1);

      // Near the end (t = 249/250): still morphing, inset nearly 176.
      await tester.pump(
        AppMotion.emphasized -
            const Duration(milliseconds: 1) -
            AppMotion.emphasized * 0.2,
      );
      final nearEndInset = leadingInset(tester);
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      expect(nearEndInset, greaterThan(170));
      expect(nearEndInset, lessThan(176));

      // Handoff frame (t = 250/250): steady capsule takes over with zero jump.
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_clusterKey), findsOneWidget);
      expect(leadingInset(tester), AppSizes.floatingNavLeadingInset);
      expect(panelTopInset(tester), 52);
      expect(navScope(tester).visible, isTrue);
      expect(navScope(tester).capsuleProgress, 1);
      expect((leadingInset(tester) - nearEndInset).abs(), lessThan(5));
      expect(childBuilds, 1);

      // Expand: 176 -> 0 continuously with no start or end jump.
      await tester.tap(find.byKey(_clusterToggleKey));
      await tester.pump();
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      expect(
        leadingInset(tester),
        closeTo(AppSizes.floatingNavLeadingInset, 1e-4),
      );
      expect(navScope(tester).visible, isFalse);

      await tester.pump(AppMotion.emphasized * 0.2);
      final expandReveal = Curves.easeOutCubic.transform(0.2);
      expect(
        leadingInset(tester),
        closeTo(AppSizes.floatingNavLeadingInset * (1 - expandReveal), 1e-4),
      );
      expect(panelTopInset(tester), closeTo(52 * (1 - expandReveal), 1e-4));
      expect(childBuilds, 1);

      await tester.pump(
        AppMotion.emphasized -
            AppMotion.emphasized * 0.2 -
            const Duration(milliseconds: 1),
      );
      final expandNearEndInset = leadingInset(tester);
      expect(expandNearEndInset, lessThan(5));
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_panelKey), findsOneWidget);
      expect(leadingInset(tester), 0);
      expect(panelTopInset(tester), 0);
      expect(expandNearEndInset, lessThan(5));
      expect(childBuilds, 1);
      expect(tester.takeException(), isNull);
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

    testWidgets('horizontal overlap logic is preserved with mid-morph progress', (
      tester,
    ) async {
      await pumpShell(
        tester,
        expanded: true,
        content: Stack(
          children: [
            const Positioned.fill(child: _HeaderProbeHost()),
            Positioned(
              left: 88,
              top: 0,
              bottom: 0,
              right: 0,
              child: FloatingNavHorizontalOffset(
                offset: 88,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Builder(
                    builder: (context) => SizedBox(
                      key: _insetProbeKey,
                      width: FloatingNavScope.headerLeadingInsetOf(context),
                      height: AppSizes.hairline,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      expect(leadingInset(tester), 0);

      await tester.tap(find.byKey(_headerToggleKey));
      await tester.pump();
      // Very early collapse: scaled band `176 * capsuleProgress` is still < 88,
      // so the pane at offset 88 does not overlap the capsule yet (0 inset).
      await tester.pump(AppMotion.emphasized * 0.01);
      final earlyProgress = 1 - (1 - Curves.easeOutCubic.transform(0.01));
      final earlyProgressClamped = earlyProgress.clamp(0.0, 1.0);
      if (176 * earlyProgressClamped < 88) {
        expect(leadingInset(tester), 0);
      }

      // Mid collapse (t = 0.2): scaled band > 88 -> yields `scaled - 88`.
      await tester.pump(AppMotion.emphasized * 0.19);
      final progressAt02 = Curves.easeOutCubic.transform(0.2);
      final expected = (176 * progressAt02 - 88).clamp(0.0, 176.0);
      expect(leadingInset(tester), closeTo(expected, 1e-3));
      expect(leadingInset(tester), greaterThan(0));

      // Fully collapsed: overlap is the steady `176 - 88 = 88`.
      await tester.pumpAndSettle();
      expect(leadingInset(tester), 88);
      expect(tester.takeException(), isNull);
    });
  });

  group('macOS traffic lights and native hit layer timing', () {
    const centers = DesktopSidebarHeader.trafficLightCenters;

    testWidgets('self-drawn dots fade first/last 30% in place (never flying) '
        'and native overlay disables during morph and restores atomically', (
      tester,
    ) async {
      final harness = await pumpShell(tester, expanded: true);
      expect(harness.lastNativeState, nativeStateArgs(true, centers));
      expect(
        tester.getCenter(find.byKey(DesktopSidebarTrafficLights.closeKey)),
        const Offset(26, 26),
      );

      // Hover behavior works in steady expanded state (T6:N preserved).
      DesktopTrafficLights.hovered.value = true;
      await tester.pump(AppMotion.fast);
      await tester.pump(AppMotion.fast);
      final closeDecorated = find.descendant(
        of: find.byKey(DesktopSidebarTrafficLights.closeKey),
        matching: find.byType(AnimatedContainer),
      );
      final hoveredFill =
          (tester.widget<AnimatedContainer>(closeDecorated.first).decoration
                  as BoxDecoration)
              .color;
      expect(hoveredFill, isNot(DesktopSidebarTrafficLights.closeColor));
      DesktopTrafficLights.hovered.value = false;
      await tester.pump(AppMotion.fast);

      // Start collapse: native overlay disabled atomically on frame 0.
      await tester.tap(find.byKey(_headerToggleKey));
      await tester.pump();
      expect(harness.lastNativeState, nativeStateArgs(false, null));
      expect(DesktopTrafficLights.hovered.value, isFalse);
      expect(dotsOpacity(tester), closeTo(1.0, 1e-9));
      expect(
        tester.getCenter(find.byKey(DesktopSidebarTrafficLights.closeKey)),
        const Offset(26, 26),
      );
      // Dots are non-hit-testable and excluded from semantics during morph.
      expect(
        find.descendant(
          of: find.byKey(BookshelfWorkspace.morphTrafficLightsKey),
          matching: find.byType(DesktopSidebarTrafficLights),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(DesktopSidebarTrafficLights.closeKey).hitTestable(),
        findsNothing,
      );
      expect(
        find
            .ancestor(
              of: find.byKey(_morphTrafficLightsKey),
              matching: find.byWidgetPredicate(
                (w) => w is ExcludeSemantics && w.excluding,
              ),
            )
            .evaluate()
            .isNotEmpty,
        isTrue,
      );

      // Early collapse (reveal 0.941): opacity mid-fade (first 30% window).
      await tester.pump(AppMotion.emphasized * 0.02);
      final earlyReveal = 1 - Curves.easeOutCubic.transform(0.02);
      expect(earlyReveal, greaterThan(0.7));
      expect(
        dotsOpacity(tester),
        closeTo(const Interval(0.7, 1.0).transform(earlyReveal), 1e-9),
      );
      expect(dotsOpacity(tester), inExclusiveRange(0.0, 1.0));
      expect(harness.lastNativeState, nativeStateArgs(false, null));

      // Past the first 30%: dots fully transparent and never move toward capsule.
      await tester.pump(AppMotion.emphasized * 0.18);
      expect(dotsOpacity(tester), 0.0);
      expect(
        tester.getCenter(find.byKey(DesktopSidebarTrafficLights.closeKey)),
        const Offset(26, 26),
      );
      expect(harness.lastNativeState, nativeStateArgs(false, null));

      // No per-tick native spam while state stays (false, null).
      final callsBeforeFinish = harness.nativeCallCount;
      await tester.pump(const Duration(milliseconds: 50));
      expect(harness.nativeCallCount, callsBeforeFinish);

      await tester.pumpAndSettle();
      expect(find.byType(DesktopSidebarTrafficLights), findsNothing);
      expect(harness.lastNativeState, nativeStateArgs(false, null));
      expect(harness.nativeCallCount, callsBeforeFinish);

      // Expand: dots invisible for most of morph, fade in over last 30%.
      await tester.tap(find.byKey(_clusterToggleKey));
      await tester.pump();
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      expect(dotsOpacity(tester), 0.0);
      expect(harness.lastNativeState, nativeStateArgs(false, null));

      // Solve easeOutCubic(t) = 0.85 so reveal = 0.85 inside last 30%.
      final tFor085 = 1 - math.pow(0.15, 1 / 3).toDouble();
      await tester.pump(AppMotion.emphasized * tFor085);
      final expandReveal = Curves.easeOutCubic.transform(tFor085);
      expect(expandReveal, inExclusiveRange(0.7, 1.0));
      expect(
        dotsOpacity(tester),
        closeTo(const Interval(0.7, 1.0).transform(expandReveal), 1e-9),
      );
      expect(dotsOpacity(tester), inExclusiveRange(0.0, 1.0));
      // Still no native overlay even while dots are partially visible: hit
      // targets stay off until steady handoff so no ghost hit can occur.
      expect(harness.lastNativeState, nativeStateArgs(false, null));
      expect(
        tester.getCenter(find.byKey(DesktopSidebarTrafficLights.closeKey)),
        const Offset(26, 26),
      );
      expect(
        find.byKey(DesktopSidebarTrafficLights.closeKey).hitTestable(),
        findsNothing,
      );

      // Jump to exact endpoint: steady header dots + native overlay mount together.
      await tester.pump(AppMotion.emphasized);
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_headerKey), findsOneWidget);
      expect(find.byKey(_morphTrafficLightsKey), findsNothing);
      expect(
        tester.getCenter(find.byKey(DesktopSidebarTrafficLights.closeKey)),
        const Offset(26, 26),
      );
      expect(harness.lastNativeState, nativeStateArgs(true, centers));

      // Hover feedback still works after handoff.
      DesktopTrafficLights.hovered.value = true;
      await tester.pump(AppMotion.fast);
      await tester.pump(AppMotion.fast);
      final restoredFill =
          (tester.widget<AnimatedContainer>(closeDecorated.first).decoration
                  as BoxDecoration)
              .color;
      expect(restoredFill, hoveredFill);
      expect(tester.takeException(), isNull);
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

    testWidgets('preview morph disables native overlay and restores it in '
        'preview steady state', (tester) async {
      final harness = await pumpShell(tester, expanded: false);
      expect(harness.lastNativeState, nativeStateArgs(false, null));
      const centers = DesktopSidebarHeader.trafficLightCenters;

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(1100, 700));
      await tester.pump();
      await mouse.moveTo(const Offset(12, 450));
      await tester.pump();
      await tester.pump(
        AppMotion.fast,
      ); // edge debounce -> preview morph starts

      expect(find.byKey(_previewKey), findsOneWidget);
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      expect(harness.lastNativeState, nativeStateArgs(false, null));
      expect(dotsOpacity(tester), 0);

      await tester.pumpAndSettle();
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_headerKey), findsOneWidget);
      expect(harness.lastNativeState, nativeStateArgs(true, centers));

      // Leave preview -> grace -> close morph disables overlay -> folded hides.
      await mouse.moveTo(const Offset(1100, 700));
      await tester.pump();
      await tester.pump(AppMotion.fast);
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      expect(harness.lastNativeState, nativeStateArgs(false, null));
      await tester.pumpAndSettle();
      expect(find.byKey(_previewKey), findsNothing);
      expect(find.byKey(_clusterKey), findsOneWidget);
      expect(harness.lastNativeState, nativeStateArgs(false, null));
      expect(tester.takeException(), isNull);
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));
  });

  group('morph controls callbacks and semantics', () {
    testWidgets('four keys stay single, back/forward/refresh match chrome and '
        'toggle reverses with matching semantics', (tester) async {
      var backs = 0;
      var forwards = 0;
      var refreshes = 0;
      await pumpShell(
        tester,
        expanded: true,
        canGoBack: false,
        canForward: true,
        canRefresh: true,
        onBack: () => backs++,
        onForward: () => forwards++,
        onRefresh: () => refreshes++,
      );
      await tester.tap(find.byKey(_headerToggleKey));
      await tester.pump();
      await tester.pump(AppMotion.emphasized * 0.3);

      expect(find.byType(DesktopWorkspaceNavControls), findsOneWidget);
      expect(
        tester.widget<IconButton>(find.byKey(_morphBackKey)).onPressed,
        isNull,
      );
      expect(
        tester.widget<IconButton>(find.byKey(_morphForwardKey)).onPressed,
        isNotNull,
      );
      expect(
        tester.widget<IconButton>(find.byKey(_morphRefreshKey)).onPressed,
        isNotNull,
      );

      final handle = tester.ensureSemantics();
      var handleDisposed = false;
      addTearDown(() {
        if (!handleDisposed) handle.dispose();
      });
      Finder semanticsTooltips(String label) => find.descendant(
        of: find.byKey(BookshelfWorkspace.morphControlsKey),
        matching: find.byWidgetPredicate(
          (w) => w is RawTooltip && w.semanticsTooltip == label,
        ),
      );
      expect(semanticsTooltips('Toggle bookshelf'), findsOneWidget);
      expect(semanticsTooltips('Back'), findsOneWidget);
      expect(semanticsTooltips('Go forward'), findsOneWidget);
      expect(semanticsTooltips('Refresh'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(BookshelfWorkspace.morphControlsKey),
          matching: find.byType(IconButton),
        ),
        findsNWidgets(4),
      );

      await tester.tap(find.byKey(_morphForwardKey));
      await tester.pump();
      await tester.tap(find.byKey(_morphRefreshKey));
      await tester.pump();
      expect(forwards, 1);
      expect(refreshes, 1);
      expect(backs, 0);
      expect(
        tester.widget<IconButton>(find.byKey(_morphBackKey)).onPressed,
        isNull,
      );

      // Mid-morph toggle reverses toward expanded and updates chrome state.
      await tester.tap(find.byKey(_morphToggleKey));
      await tester.pump();
      expect(
        DesktopChromeScope.maybeOf(
          tester.element(find.byType(BookshelfWorkspace)),
        )!.bookshelfExpanded,
        isTrue,
      );
      final toggledWidgets = find.descendant(
        of: find.byKey(BookshelfWorkspace.morphControlsKey),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.toggled != null,
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(); // post-frame `setBookshelf` notifies dependents
        if (toggledWidgets.evaluate().length == 1 &&
            tester.widget<Semantics>(toggledWidgets).properties.toggled ==
                true) {
          break;
        }
      }
      expect(semanticsTooltips('Toggle bookshelf'), findsOneWidget);
      expect(toggledWidgets, findsOneWidget);
      expect(
        tester.widget<Semantics>(toggledWidgets).properties.toggled,
        isTrue,
      );
      expect(find.byType(DesktopWorkspaceNavControls), findsOneWidget);
      handle.dispose();
      handleDisposed = true;
      await tester.pumpAndSettle();
      expect(find.byKey(_panelKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('hover preview morph and pointer hysteresis', () {
    testWidgets('preview open/close morphs the panel and four keys with no '
        'content offset shift and continuous header avoidance', (tester) async {
      var childBuilds = 0;
      await pumpShell(
        tester,
        expanded: false,
        content: Builder(
          builder: (context) {
            childBuilds++;
            return _headerAvoidanceContent();
          },
        ),
      );
      final contentLeftBefore = tester.getTopLeft(find.byKey(_contentKey)).dx;
      final expandedLeading = desktopShellIsMacOS
          ? DesktopSidebarHeader.macOSNavControlsLeading
          : AppSpacing.sm;
      final expandedWindowX = AppSpacing.sm + expandedLeading;

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(1100, 700));
      await tester.pump();
      await mouse.moveTo(const Offset(12, 450));
      await tester.pump();
      await tester.pump(AppMotion.fast); // 160ms entry debounce

      // Preview morph starts on exact capsule rect with one set of four keys.
      expect(find.byKey(_previewKey), findsOneWidget);
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      expect(find.byKey(_clusterKey), findsNothing);
      expect(morphRect(tester), const Rect.fromLTWH(8, 8, 168, 36));
      expect(tester.getTopLeft(find.byKey(_morphToggleKey)).dx, 12);
      expect(leadingInset(tester), closeTo(176, 1e-4));
      expect(panelTopInset(tester), closeTo(52, 1e-4));
      expect(navScope(tester).visible, isFalse);

      // Mid open morph (t = 0.2): continuous growth and inset 176 -> 0.
      await tester.pump(AppMotion.emphasized * 0.2);
      final previewReveal = Curves.easeOutCubic.transform(0.2);
      final midRect = morphRect(tester);
      expect(midRect.width, closeTo(168 + 72 * previewReveal, 1e-4));
      expect(
        midRect.height,
        closeTo(36 + (900 - 16 - 36) * previewReveal, 1e-4),
      );
      expect(
        tester.getTopLeft(find.byKey(_morphToggleKey)).dx,
        closeTo(12 + (expandedWindowX - 12) * previewReveal, 1e-4),
      );
      expect(leadingInset(tester), closeTo(176 * (1 - previewReveal), 1e-4));
      expect(panelTopInset(tester), closeTo(52 * (1 - previewReveal), 1e-4));
      expect(tester.getTopLeft(find.byKey(_contentKey)).dx, contentLeftBefore);
      expect(find.byType(DesktopWorkspaceNavControls), findsOneWidget);
      expect(find.byKey(_clusterKey), findsNothing);
      expect(childBuilds, 1);

      // Settled preview: exact full panel geometry, inset 0, controls in header.
      await tester.pumpAndSettle();
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_previewKey), findsOneWidget);
      expect(
        tester.getRect(find.byKey(_panelKey)),
        const Rect.fromLTWH(8, 8, 240, 884),
      );
      expect(
        tester.getTopLeft(find.byKey(_headerToggleKey)).dx,
        expandedWindowX,
      );
      expect(leadingInset(tester), 0);
      expect(panelTopInset(tester), 0);
      expect(tester.getTopLeft(find.byKey(_contentKey)).dx, contentLeftBefore);
      expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);

      // Preview interactions stay live once handed off: tapping nav does not close.
      await tester.tap(find.byKey(_navItemKey));
      await tester.pump();
      expect(find.byKey(_previewKey), findsOneWidget);

      // Leave -> grace period -> close morph (capsule never mounts early).
      await mouse.moveTo(const Offset(1100, 700));
      await tester.pump();
      await tester.pump(AppMotion.fast);
      await tester.pump(); // align ticker start with this frame timestamp
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      expect(find.byKey(_previewKey), findsOneWidget);
      expect(find.byKey(_clusterKey), findsNothing);
      expect(morphRect(tester).width, closeTo(240, 1e-3));

      await tester.pump(AppMotion.emphasized * 0.2);
      final closeProgress = Curves.easeOutCubic.transform(0.2);
      final closeReveal = 1 - closeProgress;
      expect(leadingInset(tester), closeTo(176 * (1 - closeReveal), 1e-4));
      expect(leadingInset(tester), greaterThan(10));
      expect(find.byKey(_clusterKey), findsNothing);
      expect(find.byType(DesktopWorkspaceNavControls), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(_contentKey)).dx, contentLeftBefore);

      // Near handoff -> steady capsule with no control x jump.
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      final nearEndMorphX = tester.getTopLeft(find.byKey(_morphToggleKey)).dx;
      expect(nearEndMorphX, closeTo(12, 0.2));
      await tester.pumpAndSettle();
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_previewKey), findsNothing);
      expect(find.byKey(_clusterKey), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(_clusterToggleKey)).dx, 12);
      expect(nearEndMorphX - 12, lessThan(1));
      expect(leadingInset(tester), 176);
      expect(panelTopInset(tester), 52);
      expect(navScope(tester).visible, isTrue);
      expect(childBuilds, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('minimum dwell and mid-close reentry reverse smoothly without '
        'flapping at the edge', (tester) async {
      await pumpShell(tester, expanded: false);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(1100, 700));
      await tester.pump();

      // Rapid edge grazes shorter than the 160ms debounce never open preview.
      for (var i = 0; i < 4; i++) {
        await mouse.moveTo(const Offset(12, 450));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 30));
        await mouse.moveTo(const Offset(400, 450));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(find.byKey(_previewKey), findsNothing);
      expect(find.byKey(_morphPanelKey), findsNothing);

      // Open preview, then leave within the minimum open dwell (250ms): close
      // is deferred until dwell completes; re-entering before dwell end cancels
      // the queued hide completely and never reverses the open morph.
      await mouse.moveTo(const Offset(12, 450));
      await tester.pump();
      await tester.pump(AppMotion.fast); // open starts at t=160ms
      expect(find.byKey(_previewKey), findsOneWidget);

      await tester.pump(
        const Duration(milliseconds: 40),
      ); // t=200ms since open? (40ms elapsed)
      await mouse.moveTo(const Offset(1100, 700));
      await tester.pump();
      await tester.pump(
        AppMotion.fast,
      ); // grace 160ms elapses at ~200ms since open (< 250ms dwell)
      expect(find.byKey(_previewKey), findsOneWidget);

      // Re-enter preview before minimum dwell expires -> queued hide cancelled.
      final rectBeforeReenter = morphRect(tester);
      await mouse.moveTo(rectBeforeReenter.center);
      await tester.pump();
      await tester.pump(BookshelfWorkspace.previewMinDwell);
      expect(find.byKey(_previewKey), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(
        tester.getRect(find.byKey(_panelKey)),
        const Rect.fromLTWH(8, 8, 240, 884),
      );

      // Now leave and let close morph run partway, then re-enter body mid-close:
      // preview reverses open from the current progress (no snap to capsule).
      await mouse.moveTo(const Offset(1100, 700));
      await tester.pump();
      await tester.pump(AppMotion.fast); // grace -> close morph starts
      await tester.pump(AppMotion.emphasized * 0.15);
      final closingWidth = morphRect(tester).width;
      expect(closingWidth, lessThan(240));
      expect(closingWidth, greaterThan(168));

      await mouse.moveTo(morphRect(tester).center);
      await tester.pump();
      await tester.pump();
      // Continues from closingWidth upward (never resets to 168 capsule).
      expect(morphRect(tester).width, greaterThanOrEqualTo(closingWidth - 0.5));
      await tester.pump(AppMotion.emphasized * 0.2);
      expect(morphRect(tester).width, greaterThan(closingWidth));
      expect(find.byType(DesktopWorkspaceNavControls), findsOneWidget);
      expect(find.byKey(_clusterKey), findsNothing);

      await tester.pumpAndSettle();
      expect(find.byKey(_previewKey), findsOneWidget);
      expect(find.byKey(_panelKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Escape closes morph preview and restores focus to the steady '
        'capsule switch without reopening', (tester) async {
      await pumpShell(tester, expanded: false);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(1100, 700));
      await tester.pump();
      await mouse.moveTo(const Offset(12, 450));
      await tester.pump();
      await tester.pump(AppMotion.fast);
      await tester.pumpAndSettle();
      expect(find.byKey(_previewKey), findsOneWidget);
      await mouse.moveTo(const Offset(60, 120));
      await tester.pump();
      expect(find.byKey(_previewKey), findsOneWidget);

      Focus.of(tester.element(find.text('Navigation item'))).requestFocus();
      await tester.pump();
      expect(find.byKey(_previewKey), findsOneWidget);
      final focusedContext = FocusManager.instance.primaryFocus?.context;
      expect(focusedContext, isNotNull);
      var focusInPreviewBeforeEscape = false;
      focusedContext?.visitAncestorElements((element) {
        if (element.widget.key == _previewKey) {
          focusInPreviewBeforeEscape = true;
        }
        return true;
      });
      expect(focusInPreviewBeforeEscape, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byKey(_previewKey), findsOneWidget); // closing morph mounted
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      expect(find.byType(DesktopWorkspaceNavControls), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(_previewKey), findsNothing);
      expect(find.byKey(_clusterKey), findsOneWidget);

      await tester.pump();
      await tester.pump();
      final primary = FocusManager.instance.primaryFocus;
      expect(primary, isNotNull);
      final focusedWidget = primary!.context?.widget;
      expect(focusedWidget, isNotNull);
      // Focus landed on the surviving capsule toggle (and stayed suppressed).
      expect(
        find.descendant(
          of: find.byKey(_clusterToggleKey),
          matching: find.byType(IconButton),
        ),
        findsOneWidget,
      );
      bool isInsideCapsule = false;
      primary.context?.visitAncestorElements((element) {
        final w = element.widget;
        if (w.key == _clusterToggleKey) isInsideCapsule = true;
        return true;
      });
      expect(isInsideCapsule, isTrue);
      await tester.pump(AppMotion.emphasized + AppMotion.fast);
      expect(find.byKey(_previewKey), findsNothing);
      expect(find.byKey(_clusterKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduce motion gives zero-duration preview morph and zero '
        'dwell delay on hide', (tester) async {
      await pumpShell(tester, expanded: false, disableAnimations: true);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(1100, 700));
      await tester.pump();
      await mouse.moveTo(const Offset(12, 450));
      await tester.pump();
      await tester.pump(AppMotion.fast); // entry debounce only, no morph
      expect(find.byKey(_previewKey), findsOneWidget);
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_panelKey), findsOneWidget);
      expect(leadingInset(tester), 0);

      await mouse.moveTo(const Offset(1100, 700));
      await tester.pump();
      await tester.pump(
        AppMotion.fast,
      ); // grace -> immediately hidden, no dwell/morph
      expect(find.byKey(_previewKey), findsNothing);
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_clusterKey), findsOneWidget);
      expect(leadingInset(tester), 176);
      expect(tester.takeException(), isNull);
    });
  });
}

class _HeaderProbeHost extends StatelessWidget {
  const _HeaderProbeHost();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
