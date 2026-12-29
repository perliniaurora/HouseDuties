import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/services/storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('house_duties_storage_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('AppStorage', () {
    test('returns empty storage when file does not exist', () async {
      final file = File('${tempDir.path}/missing.json');

      final storage = await AppStorage.load(file);

      expect(storage.read('anything'), isNull);
    });

    test('loads existing JSON data', () async {
      final file = File('${tempDir.path}/data.json');
      await file.writeAsString('{"name":"Alessia","enabled":true}');

      final storage = await AppStorage.load(file);

      expect(storage.read('name'), 'Alessia');
      expect(storage.read('enabled'), isTrue);
    });

    test('handles invalid JSON without throwing', () async {
      final file = File('${tempDir.path}/invalid.json');
      await file.writeAsString('{invalid json');

      final storage = await AppStorage.load(file);

      expect(storage.read('anything'), isNull);
    });

    test('writes and reads a value', () async {
      final file = File('${tempDir.path}/data.json');
      final storage = AppStorage(file, {});

      await storage.write('name', 'Alessia');

      expect(storage.read('name'), 'Alessia');
      expect(await file.exists(), isTrue);
    });

    test('persists data that can be loaded again', () async {
      final file = File('${tempDir.path}/data.json');
      final storage = AppStorage(file, {});

      await storage.write('profile', {
        'name': 'Alessia',
        'email': 'alessia@example.com',
      });

      final restored = await AppStorage.load(file);

      expect(restored.read('profile'), {
        'name': 'Alessia',
        'email': 'alessia@example.com',
      });
    });

    test('preserves previous values when writing another key', () async {
      final file = File('${tempDir.path}/data.json');
      final storage = AppStorage(file, {});

      await storage.write('first', 1);
      await storage.write('second', 2);

      expect(storage.read('first'), 1);
      expect(storage.read('second'), 2);

      final restored = await AppStorage.load(file);
      expect(restored.read('first'), 1);
      expect(restored.read('second'), 2);
    });

    test('serializes concurrent writes in order', () async {
      final file = File('${tempDir.path}/data.json');
      final storage = AppStorage(file, {});

      await Future.wait([
        storage.write('first', 1),
        storage.write('second', 2),
        storage.write('third', 3),
      ]);

      final restored = await AppStorage.load(file);

      expect(restored.read('first'), 1);
      expect(restored.read('second'), 2);
      expect(restored.read('third'), 3);
    });

    test('loads empty storage when valid JSON is not a map', () async {
      final file = File('${tempDir.path}/array.json');
      await file.writeAsString('[]');

      final storage = await AppStorage.load(file);

      expect(storage.read('anything'), isNull);
    });

    test('opens separate storage for a Firebase user', () async {
      const channel = MethodChannel('plugins.flutter.io/path_provider');

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'getApplicationDocumentsDirectory') {
              return tempDir.path;
            }
            return null;
          });

      try {
        const uid = 'user/1';
        final storage = await AppStorage.openForUser(uid);

        final safeUid = base64Url.encode(utf8.encode(uid));
        final expectedFile = File('${tempDir.path}/house_duties_$safeUid.json');

        await storage.write('name', 'Alessia');

        expect(await expectedFile.exists(), isTrue);

        final restored = await AppStorage.load(expectedFile);
        expect(restored.read('name'), 'Alessia');
      } finally {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      }
    });

    test('handles write errors without throwing', () async {
      final file = File('${tempDir.path}/missing/data.json');
      final storage = AppStorage(file, {});

      await expectLater(storage.write('name', 'Alessia'), completes);

      expect(storage.read('name'), 'Alessia');
      expect(await file.exists(), isFalse);
    });
  });
}
