import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:venera_next/foundation/app.dart';

void main() {
  group('resolveAppDataPath', () {
    test('release keeps the existing data directory', () {
      expect(
        resolveAppDataPath('/data/venera', isRelease: true),
        '/data/venera',
      );
    });

    test('debug and profile use the dev subdirectory', () {
      expect(
        resolveAppDataPath('/data/venera', isRelease: false),
        p.join('/data/venera', debugAppDataDirectoryName),
      );
    });

    test('release and debug paths do not conflict', () {
      final release = resolveAppDataPath('/data/venera', isRelease: true);
      final debug = resolveAppDataPath('/data/venera', isRelease: false);
      expect(debug, isNot(release));
      expect(p.isWithin(release, debug), isTrue);
      expect(p.equals(release, debug), isFalse);
    });
  });

  group('prepareAppDataPath', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('venera-app-data-path');
    });

    tearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    test('creates the dev directory for non-release builds', () async {
      final path = await prepareAppDataPath(root.path, isRelease: false);

      expect(path, p.join(root.path, debugAppDataDirectoryName));
      expect(Directory(path).existsSync(), isTrue);
      expect(Directory(root.path).listSync().map((entry) => entry.path), [
        path,
      ]);
    });

    test('reuses an existing dev directory', () async {
      final existing = Directory(p.join(root.path, debugAppDataDirectoryName))
        ..createSync();
      File(p.join(existing.path, 'appdata.json')).writeAsStringSync('{}');

      final path = await prepareAppDataPath(root.path, isRelease: false);

      expect(path, existing.path);
      expect(File(p.join(path, 'appdata.json')).existsSync(), isTrue);
    });

    test('does not create or touch the release directory', () async {
      final releasePath = await prepareAppDataPath(root.path, isRelease: true);

      expect(releasePath, root.path);
      expect(Directory(root.path).listSync(), isEmpty);
    });
  });
}
