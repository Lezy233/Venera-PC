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
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;

const _clusterKey = DesktopFloatingNavCluster.clusterKey;
const _toggleKey = DesktopFloatingNavCluster.toggleKey;
const _backKey = DesktopFloatingNavCluster.backKey;
const _forwardKey = DesktopFloatingNavCluster.forwardKey;
const _headerKey = ValueKey('desktop-sidebar-header');
const _previewKey = ValueKey('bookshelf-hover-preview');
const _contentKey = ValueKey('floating-nav-content');

/// Folded side tab bar (`design-spec.md` §4, §7.1): the sidebar switch and the
/// history controls move into a floating capsule at the content's top-left
/// corner, the content yields `floatingNavHeight + 2 * AppSpacing.sm`, and the
/// capsule steps aside the moment any sidebar surface owns those controls.
void _noop() {}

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
          child: Scaffold(
            body: BookshelfWorkspace(
              showToolbar: false,
              navigation: const Padding(
                padding: EdgeInsets.all(AppSpacing.sm),
                child: Text('Navigation'),
              ),
              child: const Material(child: SizedBox.expand(key: _contentKey)),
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
      '${platform.name} folded side tab bar keeps the switch, back and forward '
      'in a floating capsule and yields its band to the content',
      (tester) async {
        final harness = await pumpWorkspace(tester);

        expect(find.byKey(_headerKey), findsNothing);
        expect(find.byKey(_clusterKey), findsOneWidget);
        expect(find.byKey(_toggleKey), findsOneWidget);
        expect(find.byKey(_backKey), findsOneWidget);
        expect(find.byKey(_forwardKey), findsOneWidget);
        // Exactly one copy of each control exists while folded.
        expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.byTooltip('Go forward'), findsOneWidget);

        // Pill geometry and surface (`design-spec.md` §4).
        final cube = tester.getRect(find.byKey(_clusterKey));
        expect(cube.left, AppSpacing.sm);
        expect(cube.top, AppSpacing.sm);
        expect(cube.height, AppSizes.floatingNavHeight);
        expect(cube.width, AppSizes.floatingNavWidth);
        expect(cube.width, 3 * AppSizes.navControlWidth + AppSpacing.xs * 2);
        expect(AppSizes.floatingNavWidth, 128);

        // All three controls share one 40×36 hit target and one center line.
        final controls = [
          find.byKey(_toggleKey),
          find.byKey(_backKey),
          find.byKey(_forwardKey),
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

        // The content yields the capsule band instead of being covered.
        expect(
          DesktopFloatingNavCluster.contentInset,
          AppSizes.floatingNavHeight + AppSpacing.sm * 2,
        );
        expect(DesktopFloatingNavCluster.contentInset, 52);
        expect(contentTop(tester), DesktopFloatingNavCluster.contentInset);

        // Expanding hands the controls back to the sidebar header.
        await tester.tap(find.byKey(_toggleKey));
        await tester.pumpAndSettle();
        expect(find.byKey(_clusterKey), findsNothing);
        expect(find.byKey(_headerKey), findsOneWidget);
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
        expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.byTooltip('Go forward'), findsOneWidget);
        expect(contentTop(tester), 0);

        // Collapsing again brings the capsule back and re-reserves the band.
        await tester.tap(
          headerControl(const ValueKey('sidebar-header-toggle')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(_clusterKey), findsOneWidget);
        expect(find.byKey(_headerKey), findsNothing);
        expect(contentTop(tester), DesktopFloatingNavCluster.contentInset);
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
    expect(tester.takeException(), isNull);
  });

  testWidgets('the hover preview owns the controls and removes the capsule', (
    tester,
  ) async {
    await pumpWorkspace(tester);
    expect(find.byKey(_clusterKey), findsOneWidget);
    expect(contentTop(tester), DesktopFloatingNavCluster.contentInset);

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

    expect(find.byKey(_previewKey), findsOneWidget);
    // The preview's own header carries the controls; the capsule is gone and
    // the content band is released.
    expect(find.byKey(_clusterKey), findsNothing);
    expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byTooltip('Go forward'), findsOneWidget);
    await tester.pump(AppMotion.normal);
    expect(contentTop(tester), 0);

    // Leaving closes the preview and hands the capsule back.
    await mouse.moveTo(const Offset(1100, 700));
    await tester.pump();
    await tester.pump(AppMotion.fast + const Duration(milliseconds: 40));
    expect(find.byKey(_previewKey), findsNothing);
    expect(find.byKey(_clusterKey), findsOneWidget);
    await tester.pump(AppMotion.normal);
    expect(contentTop(tester), DesktopFloatingNavCluster.contentInset);
    expect(tester.takeException(), isNull);
  });

  testWidgets('immersive reading shows neither the capsule nor the band', (
    tester,
  ) async {
    final harness = await pumpWorkspace(tester, immersive: true);
    expect(find.byKey(_clusterKey), findsNothing);
    expect(find.byKey(_headerKey), findsNothing);
    expect(find.byTooltip('Toggle bookshelf'), findsNothing);
    expect(contentTop(tester), 0);

    // Leaving immersive restores the folded shell's capsule.
    DesktopChromeScope.setReaderActions(harness.chrome, null);
    await tester.pumpAndSettle();
    expect(find.byKey(_clusterKey), findsOneWidget);
    expect(contentTop(tester), DesktopFloatingNavCluster.contentInset);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact folded side tab bar keeps the capsule until the '
      'overlay sidebar opens', (tester) async {
    await pumpWorkspace(tester, size: const Size(600, 900));
    expect(find.byKey(_clusterKey), findsOneWidget);
    expect(contentTop(tester), DesktopFloatingNavCluster.contentInset);

    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_clusterKey), findsNothing);
    expect(find.byKey(const ValueKey('bookshelf-scrim')), findsOneWidget);
    expect(find.byKey(_headerKey), findsOneWidget);
    expect(find.byTooltip('Toggle bookshelf'), findsOneWidget);
    expect(contentTop(tester), 0);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(_clusterKey), findsOneWidget);
    expect(find.byKey(_headerKey), findsNothing);
    expect(contentTop(tester), DesktopFloatingNavCluster.contentInset);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the merged workspace top bar form never adds a capsule', (
    tester,
  ) async {
    // Non-side tab bar shells keep the switch and history controls in the
    // merged workspace row; the content keeps its full height.
    await pumpWorkspace(tester, sideTabBar: false);
    expect(find.byKey(_clusterKey), findsNothing);
    expect(contentTop(tester), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Windows side tab bar keeps the top bar and never adds a capsule',
    (tester) async {
      await pumpWorkspace(tester, expanded: false);
      expect(find.byKey(_clusterKey), findsNothing);
      expect(contentTop(tester), 0);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}

class _Harness {
  _Harness(this.chrome);

  final DesktopChromeController chrome;
  int backCalls = 0;
  int forwardCalls = 0;
}
