import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/floating_nav_scope.dart';

void main() {
  Future<void> pumpScope(
    WidgetTester tester, {
    required bool visible,
    double? capsuleProgress,
    double horizontalOffset = 0,
  }) async {
    Widget inner = SizedBox(
      width: 400,
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('progress=${FloatingNavScope.capsuleProgressOf(context)}'),
            Text('header=${FloatingNavScope.headerLeadingInsetOf(context)}'),
            Text('panel=${FloatingNavScope.panelTopInsetOf(context)}'),
            Text('visible=${FloatingNavScope.visibleOf(context)}'),
          ],
        ),
      ),
    );
    if (horizontalOffset > 0) {
      inner = FloatingNavHorizontalOffset(
        offset: horizontalOffset,
        child: inner,
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: FloatingNavScope(
            visible: visible,
            capsuleProgress: capsuleProgress,
            child: inner,
          ),
        ),
      ),
    );
  }

  String textOf(WidgetTester tester, String prefix) {
    final finder = find.textContaining('$prefix=');
    expect(finder, findsOneWidget);
    return (tester.widget<Text>(finder).data ?? '').split('=').last;
  }

  testWidgets('defaults capsuleProgress from visible for legacy hosts', (
    tester,
  ) async {
    await pumpScope(tester, visible: true);
    expect(textOf(tester, 'progress'), '1.0');
    expect(textOf(tester, 'header'), '176.0');
    expect(textOf(tester, 'panel'), '52.0');
    expect(textOf(tester, 'visible'), 'true');

    await pumpScope(tester, visible: false);
    expect(textOf(tester, 'progress'), '0.0');
    expect(textOf(tester, 'header'), '0.0');
    expect(textOf(tester, 'panel'), '0.0');
    expect(textOf(tester, 'visible'), 'false');
  });

  testWidgets('scales header and panel insets continuously by progress while '
      'keeping visible steady semantics', (tester) async {
    for (final p in <double>[0, 0.1, 0.25, 0.5, 0.75, 0.9, 1]) {
      // `visible` false mid-morph: steady bool and morph progress are separate.
      await pumpScope(tester, visible: p == 1, capsuleProgress: p);
      expect(double.parse(textOf(tester, 'progress')), p);
      expect(
        double.parse(textOf(tester, 'header')),
        closeTo(176 * p, 1e-9),
        reason: 'header inset at progress $p',
      );
      expect(
        double.parse(textOf(tester, 'panel')),
        closeTo(52 * p, 1e-9),
        reason: 'panel top inset at progress $p',
      );
      expect(textOf(tester, 'visible'), (p == 1).toString());
    }
  });

  testWidgets('preserves horizontal overlap against the scaled band', (
    tester,
  ) async {
    // At half appearance the capsule covers `[0, 88]` of the content edge.
    await pumpScope(
      tester,
      visible: false,
      capsuleProgress: 0.5,
      horizontalOffset: 40,
    );
    expect(double.parse(textOf(tester, 'header')), closeTo(48, 1e-9));

    await pumpScope(
      tester,
      visible: false,
      capsuleProgress: 0.5,
      horizontalOffset: 88,
    );
    expect(double.parse(textOf(tester, 'header')), 0);

    await pumpScope(
      tester,
      visible: false,
      capsuleProgress: 0.5,
      horizontalOffset: 100,
    );
    expect(double.parse(textOf(tester, 'header')), 0);

    await pumpScope(
      tester,
      visible: true,
      capsuleProgress: 1,
      horizontalOffset: 100,
    );
    expect(double.parse(textOf(tester, 'header')), closeTo(76, 1e-9));
  });

  testWidgets('progress change rebuilds only dependents, not child subtree', (
    tester,
  ) async {
    var childBuilds = 0;
    var headerBuilds = 0;
    final child = Builder(
      builder: (context) {
        childBuilds++;
        return const SizedBox(
          width: 300,
          height: 40,
          key: ValueKey('steady-child'),
        );
      },
    );

    Future<void> pump(double progress) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FloatingNavScope(
          visible: progress == 1,
          capsuleProgress: progress,
          child: Column(
            children: [
              Builder(
                builder: (context) {
                  headerBuilds++;
                  return FloatingNavLeadingYield(
                    inset: FloatingNavScope.headerLeadingInsetOf(context),
                    child: const SizedBox(height: 40, width: double.infinity),
                  );
                },
              ),
              child,
            ],
          ),
        ),
      ),
    );

    await pump(0);
    expect(childBuilds, 1);
    final headerBuildsAtStart = headerBuilds;
    double yielded() => tester
        .renderObject<RenderFloatingNavLeadingYield>(
          find.byType(FloatingNavLeadingYield),
        )
        .yieldedWidth;
    expect(yielded(), 0);

    await pump(0.25);
    expect(yielded(), closeTo(44, 1e-9));
    await pump(0.5);
    expect(yielded(), closeTo(88, 1e-9));
    await pump(0.75);
    expect(yielded(), closeTo(132, 1e-9));
    await pump(1);
    expect(yielded(), closeTo(176, 1e-9));

    expect(childBuilds, 1);
    expect(headerBuilds, greaterThan(headerBuildsAtStart));
  });
}
