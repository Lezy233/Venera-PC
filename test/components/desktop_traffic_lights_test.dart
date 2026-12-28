import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/desktop_traffic_lights.dart';

const _centers = [Offset(26, 26), Offset(46, 26), Offset(66, 26)];
const _centersPayload = [
  {'x': 26.0, 'y': 26.0},
  {'x': 46.0, 'y': 26.0},
  {'x': 66.0, 'y': 26.0},
];

Map<String, Object?> statePayload(bool visible, List<Offset>? centers) => {
  'visible': visible,
  'centers': centers == null
      ? null
      : [
          for (final c in centers) {'x': c.dx, 'y': c.dy},
        ],
};

/// Single atomic macOS channel `setTrafficLightsState`: every payload carries
/// both `visible` and `centers` together so native never renders an
/// intermediate frame with visible default-position buttons
/// (`design-spec.md` §4, §7.1).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    DesktopTrafficLights.hovered.value = false;
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DesktopTrafficLights.channel, null);
  });

  test('method is the single atomic setTrafficLightsState channel', () {
    expect(DesktopTrafficLights.method, 'setTrafficLightsState');
  });

  test(
    'macOS applyState sends one map payload and dedupes by (visible, centers)',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final payloads = <Map<String, Object?>>[];
      final lights = DesktopTrafficLights(
        setNativeState: (payload) async {
          payloads.add(payload);
        },
      );

      // First call always sends, even with visible=true/centers=null defaults.
      lights.applyState(visible: true, centers: null);
      lights.applyState(visible: true, centers: null); // duplicate skipped
      lights.applyState(visible: true, centers: _centers);
      lights.applyState(
        visible: true,
        centers: const [Offset(26, 26), Offset(46, 26), Offset(66, 26)],
      ); // equal by value -> skipped
      // Same centers but different visible -> sent.
      lights.applyState(visible: false, centers: _centers);
      // Back to null centers with visible=false -> sent.
      lights.applyState(visible: false, centers: null);
      // Repeat visible=true/null centers -> sent (differs from last false/null).
      lights.applyState(visible: true, centers: null);
      await Future<void>.delayed(Duration.zero);

      expect(payloads, [
        statePayload(true, null),
        statePayload(true, _centers),
        statePayload(false, _centers),
        statePayload(false, null),
        statePayload(true, null),
      ]);
    },
  );

  test('default channel sends only setTrafficLightsState map calls', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DesktopTrafficLights.channel, (call) async {
          calls.add(call);
          return null;
        });

    final lights = DesktopTrafficLights();
    lights
      ..applyState(visible: false, centers: null)
      ..applyState(visible: true, centers: _centers);
    await Future<void>.delayed(Duration.zero);

    expect(calls.length, 2);
    expect(calls.map((c) => c.method).toSet(), {'setTrafficLightsState'});
    expect(calls[0].arguments, {'visible': false, 'centers': null});
    expect(calls[1].arguments, {'visible': true, 'centers': _centersPayload});
    expect(calls.last.arguments, statePayload(true, _centers));
    // Old separate visibility / overlay methods are never sent.
    expect(
      calls.where(
        (c) =>
            c.method ==
            'setTrafficLights'
                'Visible',
      ),
      isEmpty,
    );
    expect(
      calls.where(
        (c) =>
            c.method ==
            'setTrafficLights'
                'Overlay',
      ),
      isEmpty,
    );
  });

  test('non-macOS platforms never call native code', () async {
    for (final platform in const [
      TargetPlatform.linux,
      TargetPlatform.windows,
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      final payloads = <Map<String, Object?>>[];
      final lights = DesktopTrafficLights(
        setNativeState: (payload) async {
          payloads.add(payload);
        },
      );
      lights
        ..applyState(visible: true, centers: _centers)
        ..applyState(visible: false, centers: null);
      await Future<void>.delayed(Duration.zero);
      expect(payloads, isEmpty, reason: 'platform $platform');
    }
  });

  test(
    'centers length != 3 neither calls native nor mutates dedupe state',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final payloads = <Map<String, Object?>>[];
      final lights = DesktopTrafficLights(
        setNativeState: (payload) async {
          payloads.add(payload);
        },
      );

      lights.applyState(visible: true, centers: _centers);
      lights.applyState(visible: false, centers: const []);
      lights.applyState(visible: false, centers: const [Offset(1, 1)]);
      lights.applyState(
        visible: false,
        centers: const [Offset(1, 1), Offset(2, 2), Offset(3, 3), Offset(4, 4)],
      );
      // Invalid calls did not overwrite the last sent snapshot: repeating it is
      // still a duplicate and is skipped.
      lights.applyState(visible: true, centers: _centers);
      await Future<void>.delayed(Duration.zero);

      expect(payloads, [statePayload(true, _centers)]);
    },
  );

  test('channel and callback failures degrade silently', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DesktopTrafficLights.channel, (call) async {
          throw PlatformException(code: 'bridge_down');
        });

    DesktopTrafficLights()
      ..applyState(visible: true, centers: _centers)
      ..applyState(visible: false, centers: null);
    await Future<void>.delayed(Duration.zero);

    expect(
      () => DesktopTrafficLights(
        setNativeState: (payload) {
          throw StateError('boom');
        },
      )..applyState(visible: true, centers: _centers),
      returnsNormally,
    );
    await Future<void>.delayed(Duration.zero);
  });

  Future<ByteData?> sendPlatformEvent(String method, Object? arguments) {
    final completer = Completer<ByteData?>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          DesktopTrafficLights.channel.name,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(method, arguments),
          ),
          (reply) {
            if (!completer.isCompleted) completer.complete(reply);
          },
        );
    return completer.future.timeout(const Duration(seconds: 2));
  }

  test(
    'ensureHoverHandler is idempotent and routes trafficLightsHover bool events',
    () async {
      DesktopTrafficLights.ensureHoverHandler();
      DesktopTrafficLights.ensureHoverHandler();
      var notifications = 0;
      void listener() => notifications++;
      DesktopTrafficLights.hovered.addListener(listener);
      addTearDown(() => DesktopTrafficLights.hovered.removeListener(listener));

      final reply1 = await sendPlatformEvent('trafficLightsHover', true);
      expect(reply1, isNotNull); // encoded success envelope
      expect(DesktopTrafficLights.hovered.value, isTrue);

      await sendPlatformEvent('trafficLightsHover', false);
      expect(DesktopTrafficLights.hovered.value, isFalse);
      expect(notifications, 2); // one per bool event despite 2 registrations

      // Non-bool argument is ignored without changing value or notifying.
      await sendPlatformEvent('trafficLightsHover', 'yes');
      expect(DesktopTrafficLights.hovered.value, isFalse);
      expect(notifications, 2);
    },
  );

  test(
    'unknown method is rejected with MissingPluginException semantics',
    () async {
      DesktopTrafficLights.ensureHoverHandler();
      DesktopTrafficLights.hovered.value = true;
      // MethodChannel maps a thrown MissingPluginException to a null reply
      // ("not implemented") per the platform channel protocol.
      final reply = await sendPlatformEvent('unknownTrafficLightMethod', null);
      expect(reply, isNull);
      expect(DesktopTrafficLights.hovered.value, isTrue);
    },
  );

  test(
    'applyState installs hover handler and resets hover on hide/clear',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final payloads = <Map<String, Object?>>[];
      final lights = DesktopTrafficLights(
        setNativeState: (payload) async {
          payloads.add(payload);
        },
      );

      lights.applyState(visible: true, centers: _centers);
      await sendPlatformEvent('trafficLightsHover', true);
      expect(DesktopTrafficLights.hovered.value, isTrue);

      // Duplicate applyState call is deduplicated for channel send, but hiding
      // still resets hover to false.
      lights.applyState(visible: false, centers: _centers);
      expect(DesktopTrafficLights.hovered.value, isFalse);
      lights.applyState(visible: false, centers: _centers);
      DesktopTrafficLights.hovered.value = true;
      lights.applyState(visible: false, centers: _centers); // deduped send
      expect(DesktopTrafficLights.hovered.value, isFalse);
      expect(payloads, [
        statePayload(true, _centers),
        statePayload(false, _centers),
      ]);

      // Clearing overlay with visible=true also resets hover.
      DesktopTrafficLights.hovered.value = true;
      lights.applyState(visible: true, centers: null);
      expect(DesktopTrafficLights.hovered.value, isFalse);
      await Future<void>.delayed(Duration.zero);
    },
  );
}
