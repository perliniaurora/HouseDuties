import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/account_profile.dart';

void main() {
  group('AccountProfile', () {
    test('uses empty defaults', () {
      const profile = AccountProfile();

      expect(profile.name, '');
      expect(profile.email, '');
      expect(profile.avatarCode, '');
    });

    test('serializes all fields', () {
      const profile = AccountProfile(
        name: 'Alessia',
        email: 'alessia@example.com',
        avatarCode: 'avatar_1',
      );

      expect(profile.toJson(), {
        'name': 'Alessia',
        'email': 'alessia@example.com',
        'avatarCode': 'avatar_1',
      });
    });

    test('deserializes all fields', () {
      final profile = AccountProfile.fromJson({
        'name': 'Alessia',
        'email': 'alessia@example.com',
        'avatarCode': 'avatar_2',
      });

      expect(profile.name, 'Alessia');
      expect(profile.email, 'alessia@example.com');
      expect(profile.avatarCode, 'avatar_2');
    });

    test('uses defaults for missing or null fields', () {
      final profile = AccountProfile.fromJson({'name': null, 'email': null});

      expect(profile.name, '');
      expect(profile.email, '');
      expect(profile.avatarCode, '');
    });

    test('supports serialization round trip', () {
      const original = AccountProfile(
        name: 'Mario',
        email: 'mario@example.com',
        avatarCode: 'blue',
      );

      final restored = AccountProfile.fromJson(original.toJson());

      expect(restored.name, original.name);
      expect(restored.email, original.email);
      expect(restored.avatarCode, original.avatarCode);
    });
  });
}
