import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/providers/account_profile_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/services/storage.dart';

class MemoryAppStorage extends AppStorage {
  final Map<String, dynamic> values;

  MemoryAppStorage([Map<String, dynamic>? initial])
    : values = Map<String, dynamic>.from(initial ?? {}),
      super(File('memory.json'), {});

  @override
  dynamic read(String key) => values[key];

  @override
  Future<void> write(String key, Object value) async {
    values[key] = value;
  }
}

void main() {
  ProviderContainer createContainer(MemoryAppStorage storage) {
    return ProviderContainer(
      overrides: [storageProvider.overrideWithValue(storage)],
    );
  }

  group('AccountProfileNotifier', () {
    test('starts with an empty profile', () {
      final container = createContainer(MemoryAppStorage());
      addTearDown(container.dispose);

      expect(container.read(accountProfileProvider).toJson(), {
        'name': '',
        'email': '',
        'avatarCode': '',
      });
    });

    test('restores a saved profile', () {
      final container = createContainer(
        MemoryAppStorage({
          'accountProfile': {
            'name': 'Alessia',
            'email': 'alessia@example.com',
            'avatarCode': 'blue',
          },
        }),
      );
      addTearDown(container.dispose);

      expect(container.read(accountProfileProvider).toJson(), {
        'name': 'Alessia',
        'email': 'alessia@example.com',
        'avatarCode': 'blue',
      });
    });

    test('updates profile and trims name and email', () {
      final container = createContainer(MemoryAppStorage());
      addTearDown(container.dispose);

      container
          .read(accountProfileProvider.notifier)
          .updateProfile(
            '  Alessia  ',
            '  alessia@example.com  ',
            avatarCode: 'purple',
          );

      expect(container.read(accountProfileProvider).toJson(), {
        'name': 'Alessia',
        'email': 'alessia@example.com',
        'avatarCode': 'purple',
      });
    });

    test('keeps existing avatar when no new avatar is supplied', () {
      final container = createContainer(
        MemoryAppStorage({
          'accountProfile': {
            'name': 'Alessia',
            'email': 'alessia@example.com',
            'avatarCode': 'green',
          },
        }),
      );
      addTearDown(container.dispose);

      container
          .read(accountProfileProvider.notifier)
          .updateProfile('Mario', 'mario@example.com');

      expect(container.read(accountProfileProvider).avatarCode, 'green');
    });

    test('writes updated profile to storage', () {
      final storage = MemoryAppStorage();
      final container = createContainer(storage);
      addTearDown(container.dispose);

      container
          .read(accountProfileProvider.notifier)
          .updateProfile('Alessia', 'alessia@example.com', avatarCode: 'pink');

      expect(storage.read('accountProfile'), {
        'name': 'Alessia',
        'email': 'alessia@example.com',
        'avatarCode': 'pink',
      });
    });
  });
}
