import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/services/auth_service.dart';
import 'package:house_duties/services/profile_sharing_service.dart';
import 'package:house_duties/services/sync_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;

  setUp(() {
    firestore = FakeFirebaseFirestore();
  });

  Future<void> createGroup() async {
    await firestore.collection('groups').doc('group-a').set({
      'memberUids': ['user-1'],
      'memberNames': {'user-1': 'Old name'},
      'roommates': ['Old name'],
      'memberAvatars': {},
    });
  }

  group('ProfileSharingService', () {
    test('publishes the authenticated user profile', () async {
      await createGroup();

      final firebaseAuth = MockFirebaseAuth(
        mockUser: MockUser(
          uid: 'user-1',
          displayName: 'Alessia',
          photoURL: 'avatar:plum:pet',
        ),
        signedIn: true,
      );

      final service = ProfileSharingService(
        auth: AuthService(auth: firebaseAuth),
        sync: GroupSyncService(db: firestore),
        uid: 'user-1',
      );

      await service.publish();

      final data = (await firestore.collection('groups').doc('group-a').get())
          .data()!;

      expect(data['memberNames']['user-1'], 'Alessia');
      expect(data['memberAvatars']['user-1'], 'avatar:plum:pet');
      expect(data['roommates'], contains('Alessia'));
    });

    test('does not publish when nobody is authenticated', () async {
      await createGroup();

      final firebaseAuth = MockFirebaseAuth(signedIn: false);

      final service = ProfileSharingService(
        auth: AuthService(auth: firebaseAuth),
        sync: GroupSyncService(db: firestore),
        uid: 'user-1',
      );

      await service.publish();

      final data = (await firestore.collection('groups').doc('group-a').get())
          .data()!;

      expect(data['memberNames']['user-1'], 'Old name');
    });

    test('does not publish when the authenticated UID is different', () async {
      await createGroup();

      final firebaseAuth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'user-2', displayName: 'Other user'),
        signedIn: true,
      );

      final service = ProfileSharingService(
        auth: AuthService(auth: firebaseAuth),
        sync: GroupSyncService(db: firestore),
        uid: 'user-1',
      );

      await service.publish();

      final data = (await firestore.collection('groups').doc('group-a').get())
          .data()!;

      expect(data['memberNames']['user-1'], 'Old name');
    });

    test('does not publish after dispose', () async {
      await createGroup();

      final firebaseAuth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'user-1', displayName: 'Alessia'),
        signedIn: true,
      );

      final service = ProfileSharingService(
        auth: AuthService(auth: firebaseAuth),
        sync: GroupSyncService(db: firestore),
        uid: 'user-1',
      );

      service.dispose();
      await service.publish();

      final data = (await firestore.collection('groups').doc('group-a').get())
          .data()!;

      expect(data['memberNames']['user-1'], 'Old name');
    });
  });
}
