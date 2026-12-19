import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/desktop_traffic_lights.dart';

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

  test(
    'macOS sends deduplicated vertical centers and restores with null',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final calls = <double?>[];
      final lights = DesktopTrafficLights(
        alignNative: (center) async {
          calls.add(center);
        },
      );

      // Nothing was moved yet, so a restore has nothing to undo.
      lights.align(null);
      lights.align(26);
      lights.align(26);
      lights.align(null);
      lights.align(null);
      lights.align(26);
      await Future<void>.delayed(Duration.zero);

      expect(calls, [26, null, 26]);
    },
  );

  test('non-macOS platforms never send a vertical center', () async {
    for (final platform in const [
      TargetPlatform.linux,
      TargetPlatform.windows,
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      final calls = <double?>[];
      DesktopTrafficLights(
        alignNative: (center) async {
          calls.add(center);
        },
      ).align(26);
      await Future<void>.delayed(Duration.zero);
      expect(calls, isEmpty, reason: 'platform $platform');
    }
  });

  test('default channel invokes setTrafficLightsVerticalCenter', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DesktopTrafficLights.channel, (call) async {
          calls.add(call);
          return null;
        });

    final lights = DesktopTrafficLights();
    lights.align(26);
    lights.align(null);
    await Future<void>.delayed(Duration.zero);

    expect(calls.map((c) => c.method), [
      DesktopTrafficLights.alignMethod,
      DesktopTrafficLights.alignMethod,
    ]);
    expect(calls.map((c) => c.arguments), [
      {DesktopTrafficLights.alignCenterKey: 26.0},
      {DesktopTrafficLights.alignCenterKey: null},
    ]);
  });

  test('vertical center channel failures degrade silently', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DesktopTrafficLights.channel, (call) async {
          throw PlatformException(code: 'bridge_down');
        });

    DesktopTrafficLights().align(26);
    await Future<void>.delayed(Duration.zero);

    expect(
      () => DesktopTrafficLights(
        alignNative: (center) {
          throw StateError('boom');
        },
      ).align(26),
      returnsNormally,
    );
  });
}
