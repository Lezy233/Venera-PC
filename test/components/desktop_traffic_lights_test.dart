import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/desktop_traffic_lights.dart';

/// The native macOS bridge owns one job: showing and hiding the standard
/// window buttons with the sidebar surface (`design-spec.md` §4, §7.1). The
/// buttons keep AppKit's own placement — the sidebar panel drops its top inset
/// in the side tab bar form so the Flutter header row centers on the native
/// traffic lights' default center line instead of moving them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DesktopTrafficLights.channel, null);
  });

  test(
    'macOS sends deduplicated visibility updates via the callback',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final calls = <bool>[];
      final lights = DesktopTrafficLights(
        setNativeVisible: (visible) async {
          calls.add(visible);
        },
      );

      lights.sync(false);
      lights.sync(false);
      lights.sync(true);
      lights.sync(true);
      await Future<void>.delayed(Duration.zero);

      expect(calls, [false, true]);
    },
  );

  test('non-macOS platforms never call native code', () async {
    for (final platform in const [
      TargetPlatform.linux,
      TargetPlatform.windows,
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      final calls = <bool>[];
      DesktopTrafficLights(
        setNativeVisible: (visible) async {
          calls.add(visible);
        },
      ).sync(false);
      await Future<void>.delayed(Duration.zero);
      expect(calls, isEmpty, reason: 'platform $platform');
    }
  });

  test('default channel invokes setTrafficLightsVisible with a bool', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DesktopTrafficLights.channel, (call) async {
          calls.add(call);
          return null;
        });

    final lights = DesktopTrafficLights();
    lights.sync(true);
    lights.sync(false);
    await Future<void>.delayed(Duration.zero);

    expect(calls.map((c) => c.method), [
      'setTrafficLightsVisible',
      'setTrafficLightsVisible',
    ]);
    expect(calls.map((c) => c.arguments), [true, false]);
  });

  test('visibility is the only thing the bridge sends', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DesktopTrafficLights.channel, (call) async {
          calls.add(call);
          return null;
        });

    DesktopTrafficLights()
      ..sync(true)
      ..sync(false)
      ..sync(true);
    await Future<void>.delayed(Duration.zero);

    // No placement method exists any more: the native buttons stay where
    // AppKit put them (`design-spec.md` §4, §7.1).
    expect(calls.map((c) => c.method).toSet(), {DesktopTrafficLights.method});
    expect(DesktopTrafficLights.method, 'setTrafficLightsVisible');
  });

  test('channel and callback failures degrade silently', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DesktopTrafficLights.channel, (call) async {
          throw PlatformException(code: 'bridge_down');
        });

    DesktopTrafficLights().sync(false);
    await Future<void>.delayed(Duration.zero);

    expect(
      () => DesktopTrafficLights(
        setNativeVisible: (visible) {
          throw StateError('boom');
        },
      ).sync(true),
      returnsNormally,
    );
  });
}
