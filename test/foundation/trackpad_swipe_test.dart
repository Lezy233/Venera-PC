import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/foundation/trackpad_swipe.dart';

/// Arbitration and indicator tests for `TrackpadSwipeDetector` (design §9.2 of
/// `workspace-navigation-history`).
void main() {
  var back = 0;
  var forward = 0;
  var enabled = true;
  var reader = false;
  var pointer = 100;

  setUp(() {
    back = 0;
    forward = 0;
    enabled = true;
    reader = false;
  });

  Future<void> mount(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: TrackpadSwipeDetector(
          enabled: () => enabled,
          isReaderRoute: () => reader,
          onBack: () => back++,
          onForward: () => forward++,
          child: const ColoredBox(color: Colors.white),
        ),
      ),
    );
  }

  /// Sends one pan-zoom gesture with the given cumulative [pans] and per-update
  /// [scales] (defaults to 1.0).
  Future<void> panZoom(
    WidgetTester tester, {
    required Offset start,
    required List<Offset> pans,
    List<double>? scales,
  }) async {
    final id = pointer++;
    await tester.sendEventToBinding(
      PointerPanZoomStartEvent(pointer: id, position: start),
    );
    for (var i = 0; i < pans.length; i++) {
      await tester.sendEventToBinding(
        PointerPanZoomUpdateEvent(
          pointer: id,
          position: start,
          pan: pans[i],
          panDelta: i == 0 ? pans[i] : pans[i] - pans[i - 1],
          scale: scales == null ? 1.0 : scales[i],
        ),
      );
    }
    await tester.sendEventToBinding(
      PointerPanZoomEndEvent(pointer: id, position: start),
    );
    await tester.pump();
  }

  Future<int> startGesture(WidgetTester tester, Offset start) async {
    final id = pointer++;
    await tester.sendEventToBinding(
      PointerPanZoomStartEvent(pointer: id, position: start),
    );
    await tester.pump();
    return id;
  }

  Future<void> updateGesture(
    WidgetTester tester,
    int id, {
    required Offset start,
    required Offset pan,
    double scale = 1.0,
  }) async {
    await tester.sendEventToBinding(
      PointerPanZoomUpdateEvent(
        pointer: id,
        position: start,
        pan: pan,
        panDelta: pan,
        scale: scale,
      ),
    );
    await tester.pump();
  }

  Future<void> endGesture(
    WidgetTester tester,
    int id, {
    required Offset start,
  }) async {
    await tester.sendEventToBinding(
      PointerPanZoomEndEvent(pointer: id, position: start),
    );
    await tester.pump();
  }

  Finder indicator() => find.byKey(TrackpadSwipeDetector.indicatorKey);

  Icon indicatorIcon(WidgetTester tester) => tester.widget<Icon>(
    find.descendant(of: indicator(), matching: find.byType(Icon)),
  );

  testWidgets('right swipe from anywhere in the content area triggers back', (
    tester,
  ) async {
    await mount(tester);
    // Far from both window edges.
    await panZoom(
      tester,
      start: const Offset(400, 300),
      pans: const [Offset(40, 2), Offset(90, 3), Offset(120, 4)],
    );
    expect(back, 1);
    expect(forward, 0);
  });

  testWidgets('left swipe from anywhere in the content area triggers forward', (
    tester,
  ) async {
    await mount(tester);
    await panZoom(
      tester,
      start: const Offset(400, 300),
      pans: const [Offset(-40, 2), Offset(-90, 3), Offset(-120, 4)],
    );
    expect(back, 0);
    expect(forward, 1);
  });

  testWidgets('swipe that started at the old edge still triggers', (
    tester,
  ) async {
    await mount(tester);
    await panZoom(
      tester,
      start: const Offset(4, 300),
      pans: const [Offset(90, 2), Offset(150, 3)],
    );
    expect(back, 1);
    expect(forward, 0);
  });

  testWidgets('horizontal swipe under 80px does not trigger', (tester) async {
    await mount(tester);
    await panZoom(
      tester,
      start: const Offset(400, 300),
      pans: const [Offset(40, 1), Offset(79, 2)],
    );
    expect(back, 0);
    expect(forward, 0);
  });

  testWidgets('vertical-dominant pan does not trigger', (tester) async {
    await mount(tester);
    await panZoom(
      tester,
      start: const Offset(400, 300),
      pans: const [Offset(100, 110), Offset(140, 160)],
    );
    expect(back, 0);
    expect(forward, 0);
  });

  testWidgets('pinch beyond scale tolerance cancels the whole gesture', (
    tester,
  ) async {
    await mount(tester);
    await panZoom(
      tester,
      start: const Offset(400, 300),
      pans: const [Offset(20, 0), Offset(60, 0), Offset(130, 0)],
      scales: const [1.0, 1.06, 1.0],
    );
    expect(back, 0);
    expect(forward, 0);
  });

  testWidgets('disabled detector does not trigger', (tester) async {
    await mount(tester);
    enabled = false;
    await panZoom(
      tester,
      start: const Offset(400, 300),
      pans: const [Offset(90, 2), Offset(150, 3)],
    );
    expect(back, 0);
    expect(forward, 0);
  });

  testWidgets('many updates in one gesture fire at most one callback', (
    tester,
  ) async {
    await mount(tester);
    await panZoom(
      tester,
      start: const Offset(400, 300),
      pans: const [
        Offset(30, 1),
        Offset(60, 1),
        Offset(100, 2),
        Offset(150, 2),
        Offset(200, 3),
        Offset(260, 3),
      ],
    );
    expect(back, 1);
    expect(forward, 0);
  });

  testWidgets('PointerScrollEvent never triggers navigation', (tester) async {
    await mount(tester);
    await tester.sendEventToBinding(
      const PointerScrollEvent(
        position: Offset(400, 300),
        scrollDelta: Offset(120, 0),
      ),
    );
    await tester.pump();
    expect(back, 0);
    expect(forward, 0);
    expect(indicator(), findsNothing);
  });

  testWidgets('reader route does not trigger', (tester) async {
    await mount(tester);
    reader = true;
    await panZoom(
      tester,
      start: const Offset(400, 300),
      pans: const [Offset(90, 2), Offset(150, 3)],
    );
    expect(back, 0);
    expect(forward, 0);
  });

  testWidgets('reader route never shows the indicator in either direction', (
    tester,
  ) async {
    await mount(tester);
    reader = true;
    const start = Offset(400, 300);
    for (final direction in const [1.0, -1.0]) {
      final id = await startGesture(tester, start);
      await updateGesture(
        tester,
        id,
        start: start,
        pan: Offset(40 * direction, 1),
      );
      expect(indicator(), findsNothing);
      await updateGesture(
        tester,
        id,
        start: start,
        pan: Offset(140 * direction, 2),
      );
      expect(indicator(), findsNothing);
      await endGesture(tester, id, start: start);
      expect(indicator(), findsNothing);
    }
    expect(back, 0);
    expect(forward, 0);
    await tester.pump(const Duration(milliseconds: 300));
    expect(indicator(), findsNothing);
  });

  testWidgets('switching to the reader route mid-gesture cancels and hides', (
    tester,
  ) async {
    await mount(tester);
    const start = Offset(400, 300);
    final id = await startGesture(tester, start);
    await updateGesture(tester, id, start: start, pan: const Offset(40, 1));
    expect(indicator(), findsOneWidget);

    reader = true;
    await updateGesture(tester, id, start: start, pan: const Offset(140, 2));
    expect(indicator(), findsNothing);

    await endGesture(tester, id, start: start);
    expect(back, 0);
    expect(forward, 0);
    expect(indicator(), findsNothing);
    await tester.pump(const Duration(milliseconds: 300));
    expect(indicator(), findsNothing);
  });

  testWidgets('reader route leaves pan-zoom events for the child', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var childUpdates = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: TrackpadSwipeDetector(
          enabled: () => enabled,
          isReaderRoute: () => true,
          onBack: () => back++,
          onForward: () => forward++,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerPanZoomUpdate: (_) => childUpdates++,
            child: const ColoredBox(color: Colors.white),
          ),
        ),
      ),
    );

    await panZoom(
      tester,
      start: const Offset(400, 300),
      pans: const [Offset(40, 1), Offset(90, 2), Offset(140, 2)],
    );
    expect(childUpdates, 3);
    expect(indicator(), findsNothing);
    expect(back, 0);
    expect(forward, 0);
  });

  testWidgets(
    'right swipe shows a growing left-side back indicator that fades after success',
    (tester) async {
      await mount(tester);
      const start = Offset(400, 300);
      final id = await startGesture(tester, start);

      await updateGesture(tester, id, start: start, pan: const Offset(30, 1));
      expect(indicator(), findsOneWidget);
      // Wrapped so it never intercepts pointers or focus.
      expect(
        find.ancestor(of: indicator(), matching: find.byType(IgnorePointer)),
        findsWidgets,
      );
      final smallSize = tester.getSize(indicator());
      final smallCenter = tester.getCenter(indicator());
      expect(indicatorIcon(tester).icon, Icons.arrow_back);
      // Back comes from the left edge of the content area.
      expect(smallCenter.dx, lessThan(400));

      await updateGesture(tester, id, start: start, pan: const Offset(75, 1));
      expect(indicator(), findsOneWidget);
      final largeSize = tester.getSize(indicator());
      expect(largeSize.width, greaterThan(smallSize.width));
      expect(largeSize.height, greaterThan(smallSize.height));

      await updateGesture(tester, id, start: start, pan: const Offset(100, 1));
      expect(indicator(), findsOneWidget);

      await endGesture(tester, id, start: start);
      expect(back, 1);
      expect(forward, 0);
      // Successful swipes keep the indicator up briefly, then fade it out.
      expect(indicator(), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 140));
      expect(indicator(), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      expect(indicator(), findsNothing);
    },
  );

  testWidgets(
    'left swipe shows a right-side forward indicator and fades after success',
    (tester) async {
      await mount(tester);
      const start = Offset(400, 300);
      final id = await startGesture(tester, start);

      await updateGesture(tester, id, start: start, pan: const Offset(-100, 2));
      expect(indicator(), findsOneWidget);
      expect(indicatorIcon(tester).icon, Icons.arrow_forward);
      // Forward comes from the right edge of the content area.
      expect(tester.getCenter(indicator()).dx, greaterThan(400));

      await endGesture(tester, id, start: start);
      expect(back, 0);
      expect(forward, 1);
      expect(indicator(), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 140));
      await tester.pump(const Duration(milliseconds: 200));
      expect(indicator(), findsNothing);
    },
  );

  testWidgets('release below the threshold fades the indicator out', (
    tester,
  ) async {
    await mount(tester);
    const start = Offset(400, 300);
    final id = await startGesture(tester, start);

    await updateGesture(tester, id, start: start, pan: const Offset(50, 1));
    expect(indicator(), findsOneWidget);

    await endGesture(tester, id, start: start);
    expect(back, 0);
    expect(forward, 0);
    // It may still be fading right after release, then leaves the tree.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(indicator(), findsNothing);
  });

  testWidgets('vertical-dominant update never shows the indicator', (
    tester,
  ) async {
    await mount(tester);
    const start = Offset(400, 300);
    final id = await startGesture(tester, start);

    await updateGesture(tester, id, start: start, pan: const Offset(40, 90));
    expect(indicator(), findsNothing);

    await endGesture(tester, id, start: start);
    expect(back, 0);
    expect(forward, 0);
    expect(indicator(), findsNothing);
  });

  testWidgets('pinch cancels and hides the indicator immediately', (
    tester,
  ) async {
    await mount(tester);
    const start = Offset(400, 300);
    final id = await startGesture(tester, start);

    await updateGesture(tester, id, start: start, pan: const Offset(40, 1));
    expect(indicator(), findsOneWidget);

    await updateGesture(
      tester,
      id,
      start: start,
      pan: const Offset(40, 1),
      scale: 1.06,
    );
    expect(indicator(), findsNothing);

    await endGesture(tester, id, start: start);
    expect(back, 0);
    expect(forward, 0);
  });
}
