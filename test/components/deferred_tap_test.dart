import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/deferred_tap.dart';

void main() {
  test('single tap fires after the delay', () async {
    final tap = DeferredTap(delay: const Duration(milliseconds: 20));
    var taps = 0;
    tap.onTap(() => taps++);
    expect(taps, 0, reason: 'not before the delay elapses');
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(taps, 1);
    tap.dispose();
  });

  test('double tap never fires a single tap', () async {
    final tap = DeferredTap(delay: const Duration(milliseconds: 60));
    var taps = 0;
    tap.onTap(() => taps++);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    tap.onTap(() => taps++);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(taps, 0, reason: 'a double tap belongs to the zoom gesture');
    tap.dispose();
  });

  test('two taps far apart are two singles', () async {
    final tap = DeferredTap(delay: const Duration(milliseconds: 20));
    var taps = 0;
    tap.onTap(() => taps++);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    tap.onTap(() => taps++);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(taps, 2);
    tap.dispose();
  });

  test('dispose drops a pending tap', () async {
    final tap = DeferredTap(delay: const Duration(milliseconds: 30));
    var taps = 0;
    tap.onTap(() => taps++);
    tap.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(taps, 0);
  });
}
