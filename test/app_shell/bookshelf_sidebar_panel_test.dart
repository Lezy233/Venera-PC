import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/bookshelf_preview.dart';
import 'package:venera_next/components/bookshelf_workspace.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';

import '../components/sidebar_presentation_test.dart' show settleSidebarWork;

const _panelKey = ValueKey('bookshelf-sidebar-panel');
const _previewKey = ValueKey('bookshelf-hover-preview');
const _backgroundKey = ValueKey('bookshelf-workspace-background');
const _contentKey = ValueKey('panel-test-content');

/// The sidebar surface is a floating, inset card (`design-spec.md` §1, §4,
/// §7.1): `AppSpacing.sm` inset, `AppRadius.lg` corners, 1px `shellBorder`
/// and `contentSurfaceRaised`, with the workspace offset unchanged.
void main() {
  late Directory root;
  late Map<String, dynamic> previousImplicit;

  setUp(() {
    root = Directory.systemTemp.createTempSync('bookshelf-panel-');
    App.dataPath = root.path;
    previousImplicit = Map<String, dynamic>.of(appdata.implicitData);
    appdata.settings['language'] = 'en-US';
    resetBookshelfPreview();
  });

  tearDown(() async {
    resetBookshelfPreview();
  });

  Future<void> pumpWorkspace(
    WidgetTester tester, {
    required bool expanded,
    Size size = const Size(1400, 900),
    Brightness brightness = Brightness.light,
  }) async {
    appdata.implicitData
      ..clear()
      ..['bookshelfExpanded'] = expanded;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await settleSidebarWork(tester, () => appdata.writeImplicitData());
      appdata.implicitData = previousImplicit;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      root.deleteSync(recursive: true);
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: BookshelfWorkspace(
          navigation: const Padding(
            padding: EdgeInsets.all(AppSpacing.sm),
            child: Text('Navigation'),
          ),
          child: const Material(child: SizedBox.expand(key: _contentKey)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ShapeDecoration panelDecoration(WidgetTester tester) {
    final box = tester.widget<DecoratedBox>(find.byKey(_panelKey));
    return box.decoration as ShapeDecoration;
  }

  ColorScheme panelScheme(WidgetTester tester) =>
      Theme.of(tester.element(find.byKey(_panelKey))).colorScheme;

  void expectFloatingCard(WidgetTester tester, {required bool floating}) {
    final scheme = panelScheme(tester);
    final decoration = panelDecoration(tester);
    expect(decoration.color, scheme.contentSurfaceRaised);
    // Superellipse corners with the unchanged `AppRadius.lg` radius
    // (`design-spec.md` §1, §2.2).
    expect(decoration.shape, isA<RoundedSuperellipseBorder>());
    expect(
      (decoration.shape as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(AppRadius.lg),
    );
    expect(
      (decoration.shape as RoundedSuperellipseBorder).side,
      BorderSide(color: scheme.shellBorder, width: AppSizes.hairline),
    );
    if (floating) {
      expect(decoration.shadows, isNotNull);
      expect(decoration.shadows, isNotEmpty);
      expect(
        decoration.shadows!.first.blurRadius,
        AppShadows.floating(scheme).first.blurRadius,
      );
    } else {
      expect(decoration.shadows, isNull);
    }
    // The sidebar's own widgets must not paint an opaque shell base over the
    // card.
    for (final material in tester.widgetList<Material>(
      find.descendant(
        of: find.byKey(_panelKey),
        matching: find.byType(Material),
      ),
    )) {
      expect(
        material.color,
        isNot(scheme.shellSurface),
        reason: 'sidebar content must not cover the rounded card surface',
      );
    }
  }

  testWidgets('pinned sidebar is an inset rounded card beside the content', (
    tester,
  ) async {
    await pumpWorkspace(tester, expanded: true);
    expect(find.byKey(_panelKey), findsOneWidget);
    expectFloatingCard(tester, floating: false);

    final panel = tester.getRect(find.byKey(_panelKey));
    expect(panel.left, AppSpacing.sm);
    expect(panel.top, AppSpacing.sm);
    expect(panel.bottom, 900 - AppSpacing.sm);
    expect(panel.width, AppSizes.bookshelfWidth - AppSpacing.sm * 2);

    // The workspace offset is still width * reveal; the panel is inset in
    // its column, leaving an `AppSpacing.sm` gap to the content.
    final contentLeft = tester.getTopLeft(find.byKey(_contentKey)).dx;
    expect(contentLeft, AppSizes.bookshelfWidth);
    expect(contentLeft - panel.right, AppSpacing.sm);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact overlay uses the same floating card and shadow', (
    tester,
  ) async {
    await pumpWorkspace(tester, expanded: true, size: const Size(600, 900));
    expect(find.byKey(_panelKey), findsNothing);

    await tester.tap(find.byTooltip('Toggle bookshelf'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bookshelf-scrim')), findsOneWidget);
    expect(find.byKey(_panelKey), findsOneWidget);
    expectFloatingCard(tester, floating: true);

    final panel = tester.getRect(find.byKey(_panelKey));
    expect(panel.left, AppSpacing.sm);
    expect(panel.top, AppSpacing.sm);
    expect(panel.bottom, 900 - AppSpacing.sm);
    // The overlay floats above the content: the content does not move.
    expect(tester.getTopLeft(find.byKey(_contentKey)).dx, 0);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(_panelKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hover preview uses the same floating card and shadow', (
    tester,
  ) async {
    await pumpWorkspace(tester, expanded: false);
    expect(find.byKey(_panelKey), findsNothing);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(1200, 700));
    await tester.pump();
    final hotZone = tester.getRect(
      find.byKey(const ValueKey('bookshelf-edge-hot-zone')),
    );
    await mouse.moveTo(Offset(hotZone.left + hotZone.width * 0.75, 450));
    await tester.pump();
    expect(find.byKey(_previewKey), findsNothing);
    await tester.pump(AppMotion.fast);

    expect(find.byKey(_previewKey), findsOneWidget);
    expect(find.byKey(_panelKey), findsOneWidget);
    expectFloatingCard(tester, floating: true);
    final panel = tester.getRect(find.byKey(_panelKey));
    expect(panel.left, AppSpacing.sm);
    expect(panel.width, AppSizes.bookshelfWidth - AppSpacing.sm * 2);
    expect(tester.getTopLeft(find.byKey(_contentKey)).dx, 0);
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'the ${brightness.name} workspace paints one continuous content '
      'background around the sidebar inset',
      (tester) async {
        await pumpWorkspace(tester, expanded: true, brightness: brightness);
        final scheme = panelScheme(tester);
        final background = find.byKey(_backgroundKey);
        expect(background, findsOneWidget);
        expect(
          tester.widget<ColoredBox>(background).color,
          scheme.contentSurface,
        );
        // The background covers the whole workspace, so the `AppSpacing.sm`
        // gap between the floating panel and the window edge shows the content
        // surface instead of the window base or a transparent hole
        // (`design-spec.md` §4 设计一致性不变式 ②).
        final rect = tester.getRect(background);
        expect(rect, const Offset(0, 0) & const Size(1400, 900));
        final panel = tester.getRect(find.byKey(_panelKey));
        expect(panel.left, AppSpacing.sm);
        expect(
          rect.contains(Offset(AppSpacing.sm / 2, panel.center.dy)),
          isTrue,
        );
        if (brightness == Brightness.dark) {
          // The dark gap is the dark content surface, never pure black.
          expect(rect.width, greaterThan(panel.width));
          expect(
            scheme.contentSurface.computeLuminance(),
            greaterThan(0),
            reason: '深色内容表面不得是纯黑',
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
