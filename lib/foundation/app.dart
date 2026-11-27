import 'dart:io';

import 'package:flutter/foundation.dart'
    show kProfileMode, kReleaseMode, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:yaml/yaml.dart';

import 'log.dart';

/// Debug and profile builds keep their data beside, not inside, the Release
/// directory so local testing cannot leak into what users already have.
const debugAppDataDirectoryName = 'dev';

/// Release keeps the existing path for upgrade compatibility; every other
/// build mode reads and writes the `dev/` child directory.
String resolveAppDataPath(String basePath, {required bool isRelease}) {
  if (isRelease) return basePath;
  return p.join(basePath, debugAppDataDirectoryName);
}

/// Resolves the data directory and creates the isolated debug directory.
/// Release directories are left untouched; existing data is never copied.
Future<String> prepareAppDataPath(
  String basePath, {
  required bool isRelease,
}) async {
  final path = resolveAppDataPath(basePath, isRelease: isRelease);
  if (!isRelease) {
    await Directory(path).create(recursive: true);
  }
  return path;
}

class _App {
  String version = "0.0.0";

  bool get isAndroid => Platform.isAndroid;

  bool get isIOS => Platform.isIOS;

  bool get isWindows => Platform.isWindows;

  bool get isLinux => Platform.isLinux;

  bool get isMacOS => Platform.isMacOS;

  bool get isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  bool get isMobile => Platform.isAndroid || Platform.isIOS;

  String get buildMode {
    if (kReleaseMode) return 'release';
    if (kProfileMode) return 'profile';
    return 'debug';
  }

  // Whether the app has been initialized.
  // If current Isolate is main Isolate, this value is always true.
  bool isInitialized = false;

  late String dataPath;
  late String cachePath;
  String? externalStoragePath;

  static const _windowsCompanyDirectory = 'com.github.lezy233';
  static const _windowsProductDirectory = 'VeneraNext';
  static const _legacyWindowsDirectories = [
    ('com.github.cyrilpeng', 'VeneraNext'),
    ('CyrilPeng_venera-next', 'VeneraNext'),
    ('CyrilPeng_venera-next', 'venera'),
    ('com.github.wgh136', 'venera'),
  ];

  Future<void> init() async {
    await _initVersion();
    cachePath = (await getApplicationCacheDirectory()).path;
    dataPath = await prepareAppDataPath(
      (await getApplicationSupportDirectory()).path,
      isRelease: kReleaseMode,
    );
    if (isWindows) {
      await _migrateLegacyWindowsPath(cachePath);
      await _migrateLegacyWindowsPath(dataPath);
    }
    if (isAndroid) {
      externalStoragePath = (await getExternalStorageDirectory())!.path;
    }
    // A fresh sandbox container has no cache directory yet, and callers such
    // as data import create temporary files inside it directly.
    await Directory(cachePath).create(recursive: true);
    Log.info(
      'Application data',
      'mode=$buildMode dataPath=$dataPath cachePath=$cachePath',
    );
    isInitialized = true;
  }

  @visibleForTesting
  Future<void> migrateLegacyWindowsPathForTesting(String currentPath) {
    return _migrateLegacyWindowsPath(currentPath);
  }

  Future<void> _migrateLegacyWindowsPath(String currentPath) async {
    final normalizedCurrentPath = p.normalize(currentPath);
    final appDirectoryName = p.basename(normalizedCurrentPath);
    final companyDirectory = p.basename(p.dirname(normalizedCurrentPath));
    if (companyDirectory != _windowsCompanyDirectory ||
        appDirectoryName != _windowsProductDirectory) {
      return;
    }

    final baseDirectory = p.dirname(p.dirname(normalizedCurrentPath));
    final currentDirectory = Directory(normalizedCurrentPath);
    if (!await currentDirectory.exists()) {
      await currentDirectory.create(recursive: true);
    }

    for (final (company, product) in _legacyWindowsDirectories) {
      final legacyDirectory = Directory(
        p.join(baseDirectory, company, product),
      );
      if (!await legacyDirectory.exists()) {
        continue;
      }
      await _copyMissingDirectoryContents(legacyDirectory, currentDirectory);
    }
  }

  Future<void> _copyMissingDirectoryContents(
    Directory source,
    Directory destination,
  ) async {
    if (!await destination.exists()) {
      await destination.create(recursive: true);
    }

    await for (final entity in source.list(followLinks: false)) {
      final targetPath = p.join(destination.path, p.basename(entity.path));
      if (entity is Directory) {
        await _copyMissingDirectoryContents(entity, Directory(targetPath));
      } else if (entity is File) {
        final target = File(targetPath);
        if (!await target.exists()) {
          await target.parent.create(recursive: true);
          await entity.copy(targetPath);
        }
      }
    }
  }

  Future<void> _initVersion() async {
    final pubspec = await rootBundle.loadString("pubspec.yaml");
    final data = loadYaml(pubspec);
    version = data["version"].toString().split('+').first;
  }
}

// ignore: non_constant_identifier_names
final App = _App();
