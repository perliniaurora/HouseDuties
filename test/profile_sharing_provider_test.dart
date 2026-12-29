import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/providers/auth_providers.dart';
import 'package:house_duties/providers/profile_sharing_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/services/auth_service.dart';
import 'package:house_duties/services/sync_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late MockFirebaseAuth firebaseAuth;
  late AuthService auth;
  late GroupSyncService sync;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'user-1', displayName: 'Alessia'),
      signedIn: true,
    );
    auth = AuthService(auth: firebaseAuth);
    sync = GroupSyncService(db: firestore);
  });

  Future<void> createGroup() async {
    await firestore.collection('groups').doc('group-a').set({
      'memberUids': ['user-1'],
      'memberNames': {'user-1': 'Old name'},
      'roommates': ['Old name'],
      'memberAvatars': {},
    });
  }

  ProviderContainer createContainer() {
    return ProviderContainer(
      overrides: [
        authServiceProvider.overrideWithValue(auth),
        syncServiceProvider.overrideWithValue(sync),
        currentUserIdProvider.overrideWithValue('user-1'),
      ],
    );
  }

  test('provides a ProfileSharingService using the current dependencies', () {
    final container = createContainer();

    final first = container.read(profileSharingProvider);
    final second = container.read(profileSharingProvider);

    expect(first, isA<dynamic>());
    expect(identical(first, second), isTrue);

    container.dispose();
  });

  test(
    'disposes the service when the provider container is disposed',
    () async {
      await createGroup();

      final container = createContainer();
      final service = container.read(profileSharingProvider);

      container.dispose();

      await service.publish();

      final data = (await firestore.collection('groups').doc('group-a').get())
          .data()!;

      expect(data['memberNames']['user-1'], 'Old name');
    },
  );
}
