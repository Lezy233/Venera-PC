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
}
