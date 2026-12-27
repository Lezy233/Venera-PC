import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/design_system/drag_proxy.dart';
import 'package:venera_next/design_system/tokens.dart';

/// The shared reorderable drag proxy (`design-spec.md` §4 设计一致性不变式 ③):
/// a lifted item keeps its own surface while a superellipse shell plate floats
/// behind it, and no `elevation > 0` [Material] ever appears.
void main() {
  const itemKey = ValueKey('item');
  const plateKey = ValueKey('plate');

  Widget host(
    Widget child, {
    required Animation<double> animation,
    double horizontalInset = 0,
    double verticalInset = 0,
    double radius = AppRadius.md,
    bool clipChild = false,
  }) {
    return MaterialApp(
      home: Center(
        child: SizedBox(
          key: itemKey,
          width: 240,
          height: 80,
          child: appDragProxy(
            horizontalInset: horizontalInset,
            verticalInset: verticalInset,
            radius: radius,
            surfaceKey: plateKey,
            clipChild: clipChild,
          )(child, 0, animation),
        ),
      ),
    );
  }

  testWidgets(
    'floats a superellipse shell plate without an elevation Material',
    (tester) async {
      await tester.pumpWidget(
        host(
          const SizedBox.expand(),
          animation: const AlwaysStoppedAnimation(1),
        ),
      );

      final scheme = Theme.of(tester.element(find.byKey(plateKey))).colorScheme;
      final decoration =
          tester.widget<DecoratedBox>(find.byKey(plateKey)).decoration
              as ShapeDecoration;
      expect(decoration.color, scheme.contentSurfaceRaised);
      final shape = decoration.shape as RoundedSuperellipseBorder;
      expect(shape.borderRadius, BorderRadius.circular(AppRadius.md));
      expect(
        shape.side,
        BorderSide(color: scheme.shellBorder, width: AppSizes.hairline),
      );
      expect(
        decoration.shadows?.first.blurRadius,
        AppShadows.floating(scheme).first.blurRadius,
      );
      expect(
        tester
            .widgetList<Material>(find.byType(Material))
            .where((material) => material.elevation > 0),
        isEmpty,
        reason: '拖拽代理不得再用框架默认的 elevation Material',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('insets and radius follow the resting item geometry', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const SizedBox.expand(),
        animation: const AlwaysStoppedAnimation(1),
        horizontalInset: AppSpacing.sm,
        verticalInset: AppSpacing.xs,
        radius: AppRadius.lg,
      ),
    );

    final item = tester.getRect(find.byKey(itemKey));
    final plate = tester.getRect(find.byKey(plateKey));
    expect(plate.left - item.left, AppSpacing.sm);
    expect(item.right - plate.right, AppSpacing.sm);
    expect(plate.top - item.top, AppSpacing.xs);
    expect(item.bottom - plate.bottom, AppSpacing.xs);

    final decoration =
        tester.widget<DecoratedBox>(find.byKey(plateKey)).decoration
            as ShapeDecoration;
    expect(
      (decoration.shape as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(AppRadius.lg),
    );
  });

  testWidgets('the floating shadow grows in with the lift animation', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(const SizedBox.expand(), animation: const AlwaysStoppedAnimation(0)),
    );
    final resting =
        tester.widget<DecoratedBox>(find.byKey(plateKey)).decoration
            as ShapeDecoration;
    expect(resting.shadows, isNull, reason: '未抬起时不应有阴影');

    await tester.pumpWidget(
      host(
        const SizedBox.expand(),
        animation: const AlwaysStoppedAnimation(0.5),
      ),
    );
    final half =
        tester.widget<DecoratedBox>(find.byKey(plateKey)).decoration
            as ShapeDecoration;
    final scheme = Theme.of(tester.element(find.byKey(plateKey))).colorScheme;
    final full = AppShadows.floating(scheme).first.blurRadius;
    expect(half.shadows!.first.blurRadius, greaterThan(0));
    expect(half.shadows!.first.blurRadius, lessThan(full));

    await tester.pumpWidget(
      host(const SizedBox.expand(), animation: const AlwaysStoppedAnimation(1)),
    );
    final lifted =
        tester.widget<DecoratedBox>(find.byKey(plateKey)).decoration
            as ShapeDecoration;
    expect(lifted.shadows!.first.blurRadius, full);
    expect(
      lifted.shadows!.first.offset,
      AppShadows.floating(scheme).first.offset,
    );
  });

  testWidgets('clipChild rounds an item that paints its own rectangular fill', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const ColoredBox(color: Color(0xFFFF0000), child: SizedBox.expand()),
        animation: const AlwaysStoppedAnimation(1),
      ),
    );
    expect(find.byType(ClipRSuperellipse), findsNothing);

    await tester.pumpWidget(
      host(
        const ColoredBox(color: Color(0xFFFF0000), child: SizedBox.expand()),
        animation: const AlwaysStoppedAnimation(1),
        clipChild: true,
      ),
    );
    expect(find.byType(ClipRSuperellipse), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
