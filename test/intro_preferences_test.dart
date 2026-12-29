import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/services/intro_preferences.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FailingFile implements File {
  @override
  Future<bool> exists() async => throw FileSystemException('Read failed');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingWriteFile implements File {
  @override
  Future<bool> exists() async => false;

  @override
  Future<File> writeAsString(
    String contents, {
    FileMode mode = FileMode.write,
    Encoding encoding = utf8,
    bool flush = false,
  }) async {
    throw FileSystemException('Write failed');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingPathProvider extends PathProviderPlatform {
  @override
  Future<String?> getApplicationDocumentsPath() async {
    throw Exception('Documents directory unavailable');
  }
}

class _TestPathProvider extends PathProviderPlatform {
  final String path;

  _TestPathProvider(this.path);

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('IntroPreferences', () {
    test('openAt returns unseen when marker does not exist', () async {
      final directory = await Directory.systemTemp.createTemp('intro-');
      try {
        final preferences = await IntroPreferences.openAt(
          File('${directory.path}/missing'),
        );
        expect(preferences.hasSeenIntro, isFalse);
      } finally {
        await directory.delete(recursive: true);
      }
    });

    test('openAt returns seen when marker exists', () async {
      final directory = await Directory.systemTemp.createTemp('intro-');
      try {
        final marker = File('${directory.path}/seen');
        await marker.writeAsString('seen');
        final preferences = await IntroPreferences.openAt(marker);
        expect(preferences.hasSeenIntro, isTrue);
      } finally {
        await directory.delete(recursive: true);
      }
    });

    test('openAt falls back to memory when marker cannot be read', () async {
      final preferences = await IntroPreferences.openAt(_FailingFile());
      expect(preferences.hasSeenIntro, isFalse);
      await preferences.markSeen();
      expect(preferences.hasSeenIntro, isTrue);
    });

    test('open falls back to memory when directory is unavailable', () async {
      final original = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _FailingPathProvider();
      try {
        final preferences = await IntroPreferences.open();
        expect(preferences.hasSeenIntro, isFalse);
        await preferences.markSeen();
        expect(preferences.hasSeenIntro, isTrue);
      } finally {
        PathProviderPlatform.instance = original;
      }
    });

    test('open reads and persists preferences successfully', () async {
      final directory = await Directory.systemTemp.createTemp('intro-');
      final original = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _TestPathProvider(directory.path);

      try {
        final preferences = await IntroPreferences.open();

        expect(preferences.hasSeenIntro, isFalse);

        await preferences.markSeen();

        expect(preferences.hasSeenIntro, isTrue);

        final marker = File('${directory.path}/house_duties_intro_seen');
        expect(await marker.exists(), isTrue);
        expect(await marker.readAsString(), 'seen\n');
      } finally {
        PathProviderPlatform.instance = original;
        await directory.delete(recursive: true);
      }
    });

    test('markSeen does not rewrite an existing marker', () async {
      final directory = await Directory.systemTemp.createTemp('intro-');
      try {
        final marker = File('${directory.path}/seen');
        await marker.writeAsString('original');
        final preferences = await IntroPreferences.openAt(marker);

        await preferences.markSeen();

        expect(preferences.hasSeenIntro, isTrue);
        expect(await marker.readAsString(), 'original');
      } finally {
        await directory.delete(recursive: true);
      }
    });

    test('markSeen remains usable when writing fails', () async {
      final preferences = await IntroPreferences.openAt(_FailingWriteFile());

      expect(preferences.hasSeenIntro, isFalse);

      await preferences.markSeen();

      expect(preferences.hasSeenIntro, isTrue);
    });

    test('inMemory supports both initial states', () {
      expect(IntroPreferences.inMemory().hasSeenIntro, isFalse);
      expect(
        IntroPreferences.inMemory(hasSeenIntro: true).hasSeenIntro,
        isTrue,
      );
    });
  });
}
