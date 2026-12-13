import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/foundation/trackpad_swipe.dart';

/// Arbitration tests for `TrackpadSwipeDetector` (design §9.2 of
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

  testWidgets('right swipe past 80px from left edge triggers back once', (
    tester,
  ) async {
    await mount(tester);
    await panZoom(
      tester,
      start: const Offset(10, 300),
      pans: const [Offset(40, 2), Offset(90, 3), Offset(120, 4)],
    );
    expect(back, 1);
    expect(forward, 0);
  });

  testWidgets('left swipe past 80px from left edge triggers forward once', (
    tester,
  ) async {
    await mount(tester);
    await panZoom(
      tester,
      start: const Offset(10, 300),
      pans: const [Offset(-40, 2), Offset(-90, 3), Offset(-120, 4)],
    );
    expect(back, 0);
    expect(forward, 1);
  });

  testWidgets('horizontal swipe under 80px does not trigger', (tester) async {
    await mount(tester);
    await panZoom(
      tester,
      start: const Offset(10, 300),
      pans: const [Offset(40, 1), Offset(79, 2)],
    );
    expect(back, 0);
    expect(forward, 0);
  });

  testWidgets('vertical-dominant pan does not trigger', (tester) async {
    await mount(tester);
    await panZoom(
      tester,
      start: const Offset(10, 300),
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
      start: const Offset(10, 300),
      pans: const [Offset(20, 0), Offset(60, 0), Offset(130, 0)],
      scales: const [1.0, 1.06, 1.0],
    );
    expect(back, 0);
    expect(forward, 0);
  });

  testWidgets('gesture starting away from the 24px edge does not trigger', (
    tester,
  ) async {
    await mount(tester);
    await panZoom(
      tester,
      start: const Offset(400, 300),
      pans: const [Offset(90, 2), Offset(150, 3)],
    );
    expect(back, 0);
    expect(forward, 0);
  });

  testWidgets('disabled detector does not trigger', (tester) async {
    await mount(tester);
    enabled = false;
    await panZoom(
      tester,
      start: const Offset(10, 300),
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
      start: const Offset(10, 300),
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
        position: Offset(10, 300),
        scrollDelta: Offset(120, 0),
      ),
    );
    await tester.pump();
    expect(back, 0);
    expect(forward, 0);
  });

  testWidgets('reader route does not trigger even from the edge', (
    tester,
  ) async {
    await mount(tester);
    reader = true;
    await panZoom(
      tester,
      start: const Offset(10, 300),
      pans: const [Offset(90, 2), Offset(150, 3)],
    );
    expect(back, 0);
    expect(forward, 0);
  });
}
