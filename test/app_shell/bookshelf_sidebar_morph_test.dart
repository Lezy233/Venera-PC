import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/bookshelf_preview.dart';
import 'package:venera_next/components/bookshelf_workspace.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/desktop_top_bar.dart';
import 'package:venera_next/components/desktop_traffic_lights.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;

const _panelKey = ValueKey('bookshelf-sidebar-panel');
const _morphPanelKey = BookshelfWorkspace.morphPanelKey;
const _morphControlsKey = BookshelfWorkspace.morphControlsKey;
const _morphToggleKey = BookshelfWorkspace.morphToggleKey;
const _clusterKey = DesktopFloatingNavCluster.clusterKey;
const _clusterToggleKey = DesktopFloatingNavCluster.toggleKey;
const _headerToggleKey = ValueKey('sidebar-header-toggle');
const _headerKey = ValueKey('desktop-sidebar-header');
const _scrimKey = ValueKey('bookshelf-scrim');
const _contentKey = ValueKey('morph-test-content');
const _navButtonKey = ValueKey('morph-nav-item');

class _MorphHarness {
  _MorphHarness(this.chrome);

  final DesktopChromeController chrome;
  void Function(bool disableAnimations)? _setDisableAnimations;

  void setDisableAnimations(bool value) => _setDisableAnimations!(value);
}

class _CountingChild extends StatefulWidget {
  const _CountingChild({required this.onInit});

  final VoidCallback onInit;

  @override
  State<_CountingChild> createState() => _CountingChildState();
}

class _CountingChildState extends State<_CountingChild> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) =>
      const Material(child: SizedBox.expand(key: _contentKey));
}

/// Geometry and timing contract for the sidebar-to-capsule morph layer
/// (`design-spec.md` §2.3, §4, openspec sidebar-collapse-morph task 1.1).
void main() {
  late Directory root;
  late Map<String, dynamic> previousImplicit;
  late dynamic previousLanguage;

  setUp(() {
    root = Directory.systemTemp.createTempSync('bookshelf-morph-');
    previousImplicit = Map<String, dynamic>.of(appdata.implicitData);
    previousLanguage = appdata.settings['language'];
    App.dataPath = root.path;
    appdata.settings['language'] = 'en-US';
    resetBookshelfPreview();
  });

  tearDown(() {
    resetBookshelfPreview();
  });

  Future<_MorphHarness> pumpShell(
    WidgetTester tester, {
    required bool expanded,
    Size size = const Size(1400, 900),
    bool disableAnimations = false,
    VoidCallback? onChildInit,
  }) async {
    appdata.implicitData
      ..clear()
      ..['bookshelfExpanded'] = expanded;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (_) async => false,
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      DesktopTrafficLights.channel,
      (_) async => null,
    );

    final chrome = DesktopChromeController()..setSideTabBar(true);
    final harness = _MorphHarness(chrome);
    var disableMotion = disableAnimations;
    late StateSetter harnessSetState;

    Widget buildApp() {
      return DesktopChromeScope(
        controller: chrome,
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
                    for (var i = 0; i < 6; i++)
                      SizedBox(
                        height: 48,
                        child: i == 0
                            ? TextButton(
                                key: _navButtonKey,
                                onPressed: () {},
                                child: const Text('Navigation item'),
                              )
                            : const SizedBox.shrink(),
                      ),
                    const Expanded(child: SizedBox.shrink()),
                  ],
                ),
                child: onChildInit == null
                    ? const Material(child: SizedBox.expand(key: _contentKey))
                    : _CountingChild(onInit: onChildInit),
              ),
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          harnessSetState = setState;
          return buildApp();
        },
      ),
    );
    harness._setDisableAnimations = (value) {
      disableMotion = value;
      harnessSetState(() {});
    };
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await settleSidebarWork(tester, () => appdata.writeImplicitData());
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

  double lerpValue(double a, double b, double t) => a + (b - a) * t;

  void expectSurface(
    WidgetTester tester, {
    required Rect rect,
    required double radius,
    required Color? color,
  }) {
    final finder = find.byKey(_morphPanelKey);
    final actual = tester.getRect(finder);
    expect(actual.left, closeTo(rect.left, 1e-6));
    expect(actual.top, closeTo(rect.top, 1e-6));
    expect(actual.width, closeTo(rect.width, 1e-6));
    expect(actual.height, closeTo(rect.height, 1e-6));
    final decoration =
        tester.widget<DecoratedBox>(finder).decoration as ShapeDecoration;
    final shape = decoration.shape as RoundedSuperellipseBorder;
    final borderRadius = (shape.borderRadius as BorderRadius).topLeft.x;
    expect(borderRadius, closeTo(radius, 1e-6));
    expect(decoration.color, color);
    expect(shape.side.width, AppSizes.hairline);
    expect(decoration.shadows, isNotNull);
    expect(decoration.shadows, isNotEmpty);
  }

  void expectControls(
    WidgetTester tester, {
    required Offset workspaceTopLeft,
    required double expectedX,
  }) {
    final toggle = find.byKey(_morphToggleKey);
    expect(toggle, findsOneWidget);
    expect(toggle.hitTestable(), findsOneWidget);
    expect(
      tester.getTopLeft(toggle).dx - workspaceTopLeft.dx,
      closeTo(expectedX, 1e-6),
    );
    expect(
      tester.getCenter(toggle).dy - workspaceTopLeft.dy,
      closeTo(AppSpacing.sm + AppSizes.floatingNavHeight / 2, 1e-6),
    );
  }

  double contentOpacity(WidgetTester tester) {
    final opacityFinder = find.ancestor(
      of: find.byKey(_navButtonKey),
      matching: find.descendant(
        of: find.byKey(_morphPanelKey),
        matching: find.byType(Opacity),
      ),
    );
    expect(opacityFinder, findsOneWidget);
    return tester.widget<Opacity>(opacityFinder).opacity;
  }

  void expectSingleControlsAndDisabledContent(WidgetTester tester) {
    expect(find.byType(DesktopWorkspaceNavControls), findsOneWidget);
    expect(find.byType(DesktopFloatingNavCluster), findsNothing);
    expect(find.byKey(_headerToggleKey), findsNothing);
    expect(find.byKey(_clusterToggleKey), findsNothing);
    expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
    expect(find.byTooltip('Toggle bookshelf').hitTestable(), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byTooltip('Back').hitTestable(), findsOneWidget);
    expect(find.byTooltip('Go forward'), findsOneWidget);
    expect(find.byTooltip('Go forward').hitTestable(), findsOneWidget);
    expect(find.byTooltip('Refresh'), findsOneWidget);
    expect(find.byTooltip('Refresh').hitTestable(), findsOneWidget);
    // Clipped sidebar content is not hit-testable and excluded from semantics.
    expect(find.byKey(_navButtonKey).hitTestable(), findsNothing);
    expect(
      find.ancestor(
        of: find.byKey(_navButtonKey),
        matching: find.byWidgetPredicate(
          (widget) => widget is IgnorePointer && widget.ignoring,
        ),
      ),
      findsWidgets,
    );
    expect(
      find.ancestor(
        of: find.byKey(_navButtonKey),
        matching: find.byWidgetPredicate(
          (widget) => widget is ExcludeSemantics && widget.excluding,
        ),
      ),
      findsWidgets,
    );
    // The flying four controls themselves keep their semantics and live
    // OUTSIDE the panel's superellipse clip so its corners never mask them.
    expect(
      find.ancestor(
        of: find.byKey(_morphControlsKey),
        matching: find.byWidgetPredicate(
          (widget) => widget is ExcludeSemantics && widget.excluding,
        ),
      ),
      findsNothing,
    );
    expect(
      find.ancestor(
        of: find.byKey(_morphControlsKey),
        matching: find.byKey(_morphPanelKey),
      ),
      findsNothing,
    );
  }

  group('pinned sidebar morph', () {
    for (final platform in [TargetPlatform.macOS, TargetPlatform.linux]) {
      testWidgets(
        'collapse/expand 0, 0.5, 1 frames interpolate and hand off in place '
        '(${platform.name})',
        (tester) async {
          var childMounts = 0;
          await pumpShell(
            tester,
            expanded: true,
            onChildInit: () => childMounts++,
          );
          expect(childMounts, 1);
          final workspaceRect = tester.getRect(find.byType(BookshelfWorkspace));
          final fullSurfaceRect = Rect.fromLTWH(
            AppSpacing.sm,
            AppSpacing.sm,
            AppSizes.bookshelfWidth - AppSpacing.sm * 2,
            workspaceRect.height - AppSpacing.sm * 2,
          );
          const capsuleRect = Rect.fromLTWH(
            AppSpacing.sm,
            AppSpacing.sm,
            AppSizes.floatingNavWidth,
            AppSizes.floatingNavHeight,
          );
          final expandedLeading = platform == TargetPlatform.macOS
              ? DesktopSidebarHeader.macOSNavControlsLeading
              : AppSpacing.sm;
          final expandedWindowX = AppSpacing.sm + expandedLeading;
          final capsuleWindowX = AppSpacing.sm + AppSpacing.xs;
          final scheme = Theme.of(
            tester.element(find.byKey(_panelKey)),
          ).colorScheme;

          expect(tester.getRect(find.byKey(_panelKey)), fullSurfaceRect);
          expect(
            tester.getTopLeft(find.byKey(_headerToggleKey)),
            Offset(expandedWindowX, AppSpacing.sm),
          );

          // Collapse t = 0: morph starts on the exact steady expanded surface.
          await tester.tap(find.byKey(_headerToggleKey));
          await tester.pump();
          expect(find.byKey(_morphPanelKey), findsOneWidget);
          expect(find.byKey(_panelKey), findsNothing);
          expect(find.byKey(_clusterKey), findsNothing);
          expectSurface(
            tester,
            rect: fullSurfaceRect,
            radius: AppRadius.lg,
            color: scheme.contentSurfaceRaised,
          );
          expectControls(
            tester,
            workspaceTopLeft: workspaceRect.topLeft,
            expectedX: expandedWindowX,
          );
          if (platform == TargetPlatform.macOS) {
            expect(expandedWindowX, 88);
          }
          expect(contentOpacity(tester), 1.0);
          expect(find.byType(DesktopWorkspaceNavControls), findsOneWidget);

          // Early frame (10% elapsed): content fading inside the first 35%.
          await tester.pump(AppMotion.emphasized * 0.1);
          final earlyReveal = 1 - Curves.easeOutCubic.transform(0.1);
          expect(
            contentOpacity(tester),
            closeTo(const Interval(0.65, 1.0).transform(earlyReveal), 1e-9),
          );

          // Collapse t = 0.5.
          await tester.pump(AppMotion.emphasized * 0.4);
          final midReveal = 1 - Curves.easeOutCubic.transform(0.5);
          final expectedMidRect = Rect.lerp(
            capsuleRect,
            fullSurfaceRect,
            midReveal,
          )!;
          expect(expectedMidRect.width, lessThan(fullSurfaceRect.width));
          expect(expectedMidRect.width, greaterThan(capsuleRect.width));
          expectSurface(
            tester,
            rect: expectedMidRect,
            radius: lerpValue(
              AppSizes.floatingNavHeight / 2,
              AppRadius.lg,
              midReveal,
            ),
            color: Color.lerp(
              scheme.contentSurfaceHigh,
              scheme.contentSurfaceRaised,
              midReveal,
            ),
          );
          expectControls(
            tester,
            workspaceTopLeft: workspaceRect.topLeft,
            expectedX:
                AppSpacing.sm +
                lerpValue(AppSpacing.xs, expandedLeading, midReveal),
          );
          expect(contentOpacity(tester), 0.0);
          expectSingleControlsAndDisabledContent(tester);
          expect(childMounts, 1);
          // `widget.child` content is still the same mounted subtree.
          expect(find.byKey(_contentKey), findsOneWidget);

          // Near the end (t = 249/250) morph is still mounted; at t = 1 the
          // steady capsule appears in the exact same geometry.
          await tester.pump(
            AppMotion.emphasized * 0.5 - const Duration(milliseconds: 1),
          );
          final nearEndReveal = 1 - Curves.easeOutCubic.transform(249 / 250);
          final nearEndRect = tester.getRect(find.byKey(_morphPanelKey));
          expect(nearEndRect.left, closeTo(capsuleRect.left, 1e-6));
          expect(nearEndRect.top, closeTo(capsuleRect.top, 1e-6));
          expect(
            nearEndRect.width - capsuleRect.width,
            closeTo(
              (fullSurfaceRect.width - capsuleRect.width) * nearEndReveal,
              1e-6,
            ),
          );
          expect(nearEndRect.width - capsuleRect.width, lessThan(1));

          await tester.pump(const Duration(milliseconds: 1));
          expect(find.byKey(_morphPanelKey), findsNothing);
          expect(find.byKey(_clusterKey), findsOneWidget);
          expect(tester.getRect(find.byKey(_clusterKey)), capsuleRect);
          expect(
            tester.getTopLeft(find.byKey(_clusterToggleKey)),
            Offset(capsuleWindowX, AppSpacing.sm),
          );
          expect(
            tester.getCenter(find.byKey(_clusterToggleKey)).dy -
                workspaceRect.top,
            AppSpacing.sm + DesktopSidebarHeader.controlCenterY,
          );
          final capsuleDecoration =
              tester.widget<DecoratedBox>(find.byKey(_clusterKey)).decoration
                  as ShapeDecoration;
          expect(capsuleDecoration.color, scheme.contentSurfaceHigh);
          if (platform == TargetPlatform.macOS) {
            expect(capsuleWindowX, 12);
          }
          expect(childMounts, 1);

          // Expand t = 0 starts on the capsule surface.
          await tester.tap(find.byKey(_clusterToggleKey));
          await tester.pump();
          expect(find.byKey(_morphPanelKey), findsOneWidget);
          expectSurface(
            tester,
            rect: capsuleRect,
            radius: AppSizes.floatingNavHeight / 2,
            color: scheme.contentSurfaceHigh,
          );
          expectControls(
            tester,
            workspaceTopLeft: workspaceRect.topLeft,
            expectedX: capsuleWindowX,
          );
          expect(contentOpacity(tester), 0.0);

          // Expand t = 0.5.
          await tester.pump(AppMotion.emphasized * 0.5);
          final expandMidReveal = Curves.easeOutCubic.transform(0.5);
          expectSurface(
            tester,
            rect: Rect.lerp(capsuleRect, fullSurfaceRect, expandMidReveal)!,
            radius: lerpValue(
              AppSizes.floatingNavHeight / 2,
              AppRadius.lg,
              expandMidReveal,
            ),
            color: Color.lerp(
              scheme.contentSurfaceHigh,
              scheme.contentSurfaceRaised,
              expandMidReveal,
            ),
          );
          expectControls(
            tester,
            workspaceTopLeft: workspaceRect.topLeft,
            expectedX:
                AppSpacing.sm +
                lerpValue(AppSpacing.xs, expandedLeading, expandMidReveal),
          );
          expect(
            contentOpacity(tester),
            closeTo(const Interval(0.65, 1.0).transform(expandMidReveal), 1e-9),
          );
          expectSingleControlsAndDisabledContent(tester);

          // Expand t = 1 hands off to the exact steady expanded geometry.
          await tester.pump(AppMotion.emphasized * 0.5);
          expect(find.byKey(_morphPanelKey), findsNothing);
          expect(find.byKey(_clusterKey), findsNothing);
          expect(find.byKey(_panelKey), findsOneWidget);
          expect(tester.getRect(find.byKey(_panelKey)), fullSurfaceRect);
          expect(
            tester.getTopLeft(find.byKey(_headerToggleKey)),
            Offset(expandedWindowX, AppSpacing.sm),
          );
          expect(
            tester.getCenter(find.byKey(_headerToggleKey)).dy -
                workspaceRect.top,
            AppSpacing.sm + DesktopSidebarHeader.controlCenterY,
          );
          expect(childMounts, 1);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant.only(platform),
      );
    }

    testWidgets('mid-morph reversal continues from the current progress '
        'without resetting or remounting', (tester) async {
      await pumpShell(tester, expanded: true);
      await tester.tap(find.byKey(_headerToggleKey));
      await tester.pump();
      await tester.pump(AppMotion.emphasized * 0.3);

      final beforeReverseRect = tester.getRect(find.byKey(_morphPanelKey));
      final beforeReverseX = tester.getTopLeft(find.byKey(_morphToggleKey)).dx;
      expect(beforeReverseRect.width, lessThan(240));
      expect(beforeReverseX, greaterThan(12));

      // Tap the morph's own toggle mid-flight to reverse.
      await tester.tap(find.byKey(_morphToggleKey));
      await tester.pump();
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      final atReverseRect = tester.getRect(find.byKey(_morphPanelKey));
      final atReverseX = tester.getTopLeft(find.byKey(_morphToggleKey)).dx;
      expect(atReverseRect.width, closeTo(beforeReverseRect.width, 1e-6));
      expect(atReverseX, closeTo(beforeReverseX, 1e-6));

      // Reversing: width and controls x move back toward the expanded panel.
      await tester.pump(AppMotion.emphasized * 0.2);
      final afterReverseRect = tester.getRect(find.byKey(_morphPanelKey));
      final afterReverseX = tester.getTopLeft(find.byKey(_morphToggleKey)).dx;
      expect(afterReverseRect.width, greaterThan(beforeReverseRect.width));
      expect(afterReverseX, greaterThan(beforeReverseX));
      expectSingleControlsAndDisabledContent(tester);

      await tester.pumpAndSettle();
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_panelKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('macOS window controls travel x 88 -> 12 and back at y 26', (
      tester,
    ) async {
      await pumpShell(tester, expanded: true);
      await tester.tap(find.byKey(_headerToggleKey));
      await tester.pump();
      expect(
        tester.getTopLeft(find.byKey(_morphToggleKey)).dx,
        AppSpacing.sm + DesktopSidebarHeader.macOSNavControlsLeading,
      );
      expect(tester.getTopLeft(find.byKey(_morphToggleKey)).dx, 88);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(_clusterToggleKey)).dx,
        AppSpacing.sm + AppSpacing.xs,
      );
      expect(tester.getTopLeft(find.byKey(_clusterToggleKey)).dx, 12);
      expect(tester.takeException(), isNull);
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));
  });

  group('capsule-origin regression', () {
    testWidgets(
      'expansion starts on exact capsule rect, never becomes ellipse and never clips controls',
      (tester) async {
        await pumpShell(tester, expanded: false);
        final workspaceRect = tester.getRect(find.byType(BookshelfWorkspace));
        final capsuleOrigin =
            workspaceRect.topLeft + const Offset(AppSpacing.sm, AppSpacing.sm);

        await tester.tap(find.byKey(_clusterToggleKey));
        await tester.pump();
        var previousWidth = AppSizes.floatingNavWidth;
        var previousFraction = 0.0;
        for (final fraction in <double>[0.05, 0.15, 0.35, 0.65]) {
          await tester.pump(
            AppMotion.emphasized * (fraction - previousFraction),
          );
          previousFraction = fraction;
          final surfaceRect = tester.getRect(find.byKey(_morphPanelKey));
          expect(surfaceRect.topLeft, capsuleOrigin);
          expect(surfaceRect.width, greaterThanOrEqualTo(previousWidth));
          previousWidth = surfaceRect.width;

          final decoration =
              tester.widget<DecoratedBox>(find.byKey(_morphPanelKey)).decoration
                  as ShapeDecoration;
          final radius =
              ((decoration.shape as RoundedSuperellipseBorder).borderRadius
                      as BorderRadius)
                  .topLeft
                  .x;
          expect(radius, greaterThanOrEqualTo(AppRadius.lg));
          expect(radius, lessThanOrEqualTo(AppSizes.floatingNavHeight / 2));

          expect(
            find.ancestor(
              of: find.byKey(_morphControlsKey),
              matching: find.byKey(_morphPanelKey),
            ),
            findsNothing,
          );
          for (final key in [
            _morphToggleKey,
            BookshelfWorkspace.morphBackKey,
            BookshelfWorkspace.morphForwardKey,
            BookshelfWorkspace.morphRefreshKey,
          ]) {
            expect(find.byKey(key).hitTestable(), findsOneWidget);
          }
        }
        await tester.pumpAndSettle();
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  });

  group('reduce motion', () {
    testWidgets('disableAnimations toggles land in one frame with no morph', (
      tester,
    ) async {
      await pumpShell(tester, expanded: true, disableAnimations: true);
      await tester.tap(find.byKey(_headerToggleKey));
      await tester.pump();
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_clusterKey), findsOneWidget);

      await tester.tap(find.byKey(_clusterToggleKey));
      await tester.pump();
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_panelKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('enabling disableAnimations mid-morph clears the morph layer '
        'at the endpoint immediately', (tester) async {
      final harness = await pumpShell(tester, expanded: true);
      await tester.tap(find.byKey(_headerToggleKey));
      await tester.pump();
      await tester.pump(AppMotion.emphasized * 0.3);
      expect(find.byKey(_morphPanelKey), findsOneWidget);

      harness.setDisableAnimations(true);
      await tester.pump();
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_clusterKey), findsOneWidget);
      expect(
        tester.getRect(find.byKey(_clusterKey)),
        const Rect.fromLTWH(8, 8, 168, 36),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('compact overlay morph', () {
    testWidgets('open and Escape close morph the surface and controls without '
        'moving content; scrim follows reveal', (tester) async {
      await pumpShell(tester, expanded: false, size: const Size(600, 900));
      final workspaceRect = tester.getRect(find.byType(BookshelfWorkspace));
      const capsuleRect = Rect.fromLTWH(8, 8, 168, 36);
      final fullSurfaceRect = Rect.fromLTWH(
        AppSpacing.sm,
        AppSpacing.sm,
        AppSizes.bookshelfWidth - AppSpacing.sm * 2,
        900 - AppSpacing.sm * 2,
      );
      final scheme = Theme.of(
        tester.element(find.byType(BookshelfWorkspace)),
      ).colorScheme;
      expect(find.byKey(_clusterKey), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(_contentKey)), workspaceRect.topLeft);

      // Open compact overlay: t = 0 morph surface equals the capsule.
      await tester.tap(find.byKey(_clusterToggleKey));
      await tester.pump();
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      expectSurface(
        tester,
        rect: capsuleRect,
        radius: AppSizes.floatingNavHeight / 2,
        color: scheme.contentSurfaceHigh,
      );
      expectControls(
        tester,
        workspaceTopLeft: workspaceRect.topLeft,
        expectedX: AppSpacing.sm + AppSpacing.xs,
      );
      expect(find.byKey(_scrimKey), findsOneWidget);
      expect(
        tester.widget<ModalBarrier>(find.byKey(_scrimKey)).color,
        scheme.scrim.withValues(alpha: 0),
      );
      expect(tester.getTopLeft(find.byKey(_contentKey)), workspaceRect.topLeft);

      // Mid open: rect/controls interpolate; content still does not slide.
      await tester.pump(AppMotion.emphasized * 0.5);
      final midReveal = Curves.easeOutCubic.transform(0.5);
      expectSurface(
        tester,
        rect: Rect.lerp(capsuleRect, fullSurfaceRect, midReveal)!,
        radius: lerpValue(
          AppSizes.floatingNavHeight / 2,
          AppRadius.lg,
          midReveal,
        ),
        color: Color.lerp(
          scheme.contentSurfaceHigh,
          scheme.contentSurfaceRaised,
          midReveal,
        ),
      );
      expectControls(
        tester,
        workspaceTopLeft: workspaceRect.topLeft,
        expectedX:
            AppSpacing.sm +
            lerpValue(
              AppSpacing.xs,
              desktopShellIsMacOS
                  ? DesktopSidebarHeader.macOSNavControlsLeading
                  : AppSpacing.sm,
              midReveal,
            ),
      );
      expect(
        tester.widget<ModalBarrier>(find.byKey(_scrimKey)).color,
        scheme.scrim.withValues(
          alpha: AppOpacity.selectedContainer * midReveal,
        ),
      );
      expectSingleControlsAndDisabledContent(tester);
      expect(tester.getTopLeft(find.byKey(_contentKey)), workspaceRect.topLeft);

      await tester.pump(AppMotion.emphasized * 0.5);
      await tester.pump(AppMotion.emphasized * 0.5);
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_panelKey), findsOneWidget);
      expect(find.byKey(_headerKey), findsOneWidget);
      expect(find.byKey(_clusterKey), findsNothing);
      expect(tester.getRect(find.byKey(_panelKey)), fullSurfaceRect);

      // Reverse the open morph itself via Escape mid-close, then finish close.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(AppMotion.emphasized * 0.4);
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      final closeX = tester.getTopLeft(find.byKey(_morphToggleKey)).dx;
      final expandedX =
          AppSpacing.sm +
          (desktopShellIsMacOS
              ? DesktopSidebarHeader.macOSNavControlsLeading
              : AppSpacing.sm);
      expect(closeX, lessThan(expandedX));
      expect(closeX, greaterThan(12));

      // Reopen via morph toggle mid-close -> reverses back toward expanded.
      await tester.tap(find.byKey(_morphToggleKey));
      await tester.pump();
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(_morphToggleKey)).dx,
        closeTo(closeX, 1e-6),
      );
      await tester.pump(AppMotion.emphasized * 0.2);
      expect(
        tester.getTopLeft(find.byKey(_morphToggleKey)).dx,
        greaterThan(closeX),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_panelKey), findsOneWidget);

      // Close fully to the capsule with zero handoff jump.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byKey(_morphPanelKey), findsOneWidget);
      expectSurface(
        tester,
        rect: fullSurfaceRect,
        radius: AppRadius.lg,
        color: scheme.contentSurfaceRaised,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_morphPanelKey), findsNothing);
      expect(find.byKey(_scrimKey), findsNothing);
      expect(find.byKey(_clusterKey), findsOneWidget);
      expect(tester.getRect(find.byKey(_clusterKey)), capsuleRect);
      expect(
        tester.getTopLeft(find.byKey(_clusterToggleKey)),
        workspaceRect.topLeft + const Offset(12, 8),
      );
      expect(tester.getTopLeft(find.byKey(_contentKey)), workspaceRect.topLeft);
      expect(tester.takeException(), isNull);
    });
  });
}
