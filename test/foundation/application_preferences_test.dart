import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/application_configuration.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/global_preference_store.dart';

void main() {
  test(
    'network configuration filters malformed DNS and snapshots its values',
    () {
      final values = <String, Object?>{
        'proxy': 'user:pass@localhost:7897',
        'enableDnsOverrides': true,
        'dnsOverrides': <Object, Object>{
          'example.test': '127.0.0.1',
          42: 'invalid',
          'bad': false,
        },
        'downloadThreads': 99,
      };
      final config = NetworkConfiguration.read((key) => values[key]);
      expect(config.proxy, 'user:pass@localhost:7897');
      expect(config.effectiveDnsOverrides, {
        'example.test': ['127.0.0.1'],
      });
      expect(config.downloadThreads, 16);
      (values['dnsOverrides'] as Map)['example.test'] = '127.0.0.2';
      expect(config.dnsOverrides['example.test'], '127.0.0.1');
      expect(
        () => config.dnsOverrides['new'] = 'address',
        throwsUnsupportedError,
      );
    },
  );

  test(
    'invalid network values retain secure TLS and disabled DNS defaults',
    () {
      final config = NetworkConfiguration.read((_) => 'invalid');
      expect(config.sni, isTrue);
      expect(config.ignoreBadCertificate, isFalse);
      expect(config.effectiveDnsOverrides, isEmpty);
      expect(config.downloadThreads, 5);
      final disabled = NetworkConfiguration.read(
        (key) => {'sni': false, 'ignoreBadCertificate': true}[key],
      );
      expect(disabled.sni, isFalse);
      expect(disabled.ignoreBadCertificate, isTrue);
    },
  );

  test('appearance keeps legacy colors and rejects unsupported values', () {
    for (final color in ['yellow', 'cyan', 'blue']) {
      expect(
        AppearanceConfiguration.read(
          (key) => key == 'color' ? color : 'dark',
        ).color,
        color,
      );
    }
    final invalid = AppearanceConfiguration.read((_) => 42);
    expect(invalid.color, 'system');
    expect(invalid.themeMode, 'system');
  });

  test(
    'workspace tab bar position defaults to side and rejects invalid values',
    () {
      const preference = WorkspacePreferences.tabBarPosition;
      expect(preference.key, 'workspaceTabBarPosition');
      expect(applicationPreferenceDefaults[preference.key], 'side');
      for (final raw in <Object?>[
        null,
        '',
        'bottom',
        'TOP',
        1,
        true,
        <Object?>[],
        <String, Object?>{},
      ]) {
        expect(preference.normalize(raw), 'side', reason: '$raw');
      }
      expect(preference.normalize('top'), 'top');
      expect(preference.normalize('side'), 'side');
    },
  );

  test('old settings without a tab bar position read back as side', () {
    final raw = appdata.toJson()['settings'] as Map<String, dynamic>;
    final hadKey = raw.containsKey('workspaceTabBarPosition');
    final previous = raw['workspaceTabBarPosition'];
    addTearDown(() {
      if (hadKey) {
        raw['workspaceTabBarPosition'] = previous;
      } else {
        raw.remove('workspaceTabBarPosition');
      }
    });
    final store = GlobalPreferenceStore(appdata.settings);
    raw.remove('workspaceTabBarPosition');
    expect(store.read(WorkspacePreferences.tabBarPosition), 'side');
    raw['workspaceTabBarPosition'] = 'diagonal';
    expect(store.read(WorkspacePreferences.tabBarPosition), 'side');
    raw['workspaceTabBarPosition'] = 'side';
    expect(store.read(WorkspacePreferences.tabBarPosition), 'side');
    // An already stored "top" keeps the horizontal tab bar.
    raw['workspaceTabBarPosition'] = 'top';
    expect(store.read(WorkspacePreferences.tabBarPosition), 'top');
    store.write(WorkspacePreferences.tabBarPosition, 'diagonal');
    expect(appdata.settings['workspaceTabBarPosition'], 'side');
  });

  test(
    'global bindings preserve device exclusions and existing stored keys',
    () async {
      final directory = Directory.systemTemp.createTempSync(
        'venera-config-test-',
      );
      App.dataPath = directory.path;
      final previousHistory = List<String>.from(appdata.searchHistory);
      final previous =
          jsonDecode(jsonEncode(appdata.toJson()['settings'])) as Map;
      addTearDown(() async {
        await appdata.saveData(false);
        previous.forEach((key, value) => appdata.settings[key] = value);
        appdata.searchHistory = previousHistory;
        directory.deleteSync(recursive: true);
      });
      final store = GlobalPreferenceStore(appdata.settings);
      store.write(NetworkPreferences.proxy, 'direct');
      store.write(NetworkPreferences.downloadThreads, 8);
      store.write(AppearancePreferences.themeMode, 'dark');
      expect(appdata.settings['proxy'], 'direct');
      expect(appdata.settings['downloadThreads'], 8);
      expect(store.appearance.themeMode, 'dark');
      expect(
        appdata.toJson()['settings']['deviceSpecificSettings'],
        previous['deviceSpecificSettings'],
      );
      final imported = Map<String, dynamic>.from(
        appdata.toJson()['settings'] as Map,
      );
      imported['proxy'] = 'remote-proxy';
      await appdata.syncData({
        'settings': imported,
        'searchHistory': <String>[],
      });
      await appdata.saveData(false);
      expect(store.network.proxy, 'direct');
    },
  );
}
