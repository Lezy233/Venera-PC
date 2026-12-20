import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/desktop_traffic_lights.dart';

/// The native macOS bridge owns two jobs: showing/hiding the standard window
/// buttons and placing the close button's center inside the sidebar panel
/// (`design-spec.md` §4, §7.1). The buttons themselves stay native so the flat
/// system colours and the zoom button's hover menu survive; no Dart code draws
/// or clicks them.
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
      final visibilityCalls = <bool>[];
      final centerCalls = <Offset?>[];
      DesktopTrafficLights(
          setNativeVisible: (visible) async {
            visibilityCalls.add(visible);
          },
          setNativeCenter: (center) async {
            centerCalls.add(center);
          },
        )
        ..sync(false)
        ..alignCenter(const Offset(26, 26))
        ..alignCenter(null);
      await Future<void>.delayed(Duration.zero);
      expect(visibilityCalls, isEmpty, reason: 'platform $platform');
      expect(centerCalls, isEmpty, reason: 'platform $platform');
    }
  });

  test('center requests are deduplicated and cleared with null', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final centers = <Offset?>[];
    final lights = DesktopTrafficLights(
      setNativeCenter: (center) async {
        centers.add(center);
      },
    );

    lights.alignCenter(const Offset(26, 26));
    lights.alignCenter(const Offset(26, 26));
    lights.alignCenter(null);
    lights.alignCenter(null);
    // A cleared request may be re-sent: the header mounts again on preview.
    lights.alignCenter(const Offset(26, 26));
    await Future<void>.delayed(Duration.zero);

    expect(centers, [const Offset(26, 26), null, const Offset(26, 26)]);
  });

  test(
    'default channel maps visibility and center onto the method channel',
    () async {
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
      lights.alignCenter(const Offset(26, 26));
      lights.alignCenter(null);
      await Future<void>.delayed(Duration.zero);

      expect(calls.map((c) => c.method), [
        'setTrafficLightsVisible',
        'setTrafficLightsVisible',
        'setTrafficLightsCenter',
        'setTrafficLightsCenter',
      ]);
      expect(calls.map((c) => c.arguments), [
        true,
        false,
        {'x': 26.0, 'y': 26.0},
        null,
      ]);
    },
  );

  test('channel and callback failures degrade silently', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DesktopTrafficLights.channel, (call) async {
          throw PlatformException(code: 'bridge_down');
        });

    DesktopTrafficLights()
      ..sync(false)
      ..alignCenter(const Offset(26, 26))
      ..alignCenter(null);
    await Future<void>.delayed(Duration.zero);

    expect(
      () =>
          DesktopTrafficLights(
              setNativeVisible: (visible) {
                throw StateError('boom');
              },
              setNativeCenter: (center) {
                throw StateError('boom');
              },
            )
            ..sync(true)
            ..alignCenter(const Offset(26, 26)),
      returnsNormally,
    );
  });
}
