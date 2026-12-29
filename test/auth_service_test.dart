import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/services/auth_service.dart';

void main() {
  group('AuthService', () {
    test('returns the current authenticated user', () {
      final user = MockUser(uid: 'user-1', email: 'test@example.com');
      final auth = MockFirebaseAuth(mockUser: user, signedIn: true);
      final service = AuthService(auth: auth);

      expect(service.currentUser?.uid, 'user-1');
      expect(service.currentUser?.email, 'test@example.com');
    });

    test('returns null when no user is authenticated', () {
      final service = AuthService(auth: MockFirebaseAuth(signedIn: false));

      expect(service.currentUser, isNull);
    });

    test('login trims the email and authenticates the user', () async {
      final auth = MockFirebaseAuth(signedIn: false);
      final service = AuthService(auth: auth);

      final result = await service.login(
        email: ' test@example.com ',
        password: 'password123',
      );

      expect(result.user, isNotNull);
      expect(service.currentUser, isNotNull);
    });

    test('register creates an account using trimmed email and name', () async {
      final auth = MockFirebaseAuth(signedIn: false);
      final service = AuthService(auth: auth);

      final result = await service.register(
        name: '  Alessia  ',
        email: ' alessia@example.com ',
        password: 'password123',
      );

      expect(result.user, isNotNull);
      expect(service.currentUser?.email, 'alessia@example.com');
      expect(service.currentUser?.displayName, 'Alessia');
    });

    test('updateName trims the display name', () async {
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'user-1', email: 'test@example.com'),
        signedIn: true,
      );
      final service = AuthService(auth: auth);

      await service.updateName('  Alessia  ');

      expect(service.currentUser?.displayName, 'Alessia');
    });

    test('resetPassword trims the email', () async {
      final service = AuthService(auth: MockFirebaseAuth(signedIn: false));

      await expectLater(service.resetPassword(' test@example.com '), completes);
    });

    test('logout signs out the current user', () async {
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'user-1'),
        signedIn: true,
      );
      final service = AuthService(auth: auth);

      await service.logout();

      expect(service.currentUser, isNull);
    });

    test('userChanges emits the authentication state', () async {
      final user = MockUser(uid: 'user-1');
      final service = AuthService(
        auth: MockFirebaseAuth(mockUser: user, signedIn: true),
      );

      expect(await service.userChanges.first, isNotNull);
    });

    test('updateName throws when nobody is authenticated', () async {
      final service = AuthService(auth: MockFirebaseAuth(signedIn: false));

      await expectLater(
        service.updateName('Alessia'),
        throwsA(isA<StateError>()),
      );
    });

    test('updatePassword throws when nobody is authenticated', () async {
      final service = AuthService(auth: MockFirebaseAuth(signedIn: false));

      await expectLater(
        service.updatePassword('newPassword123'),
        throwsA(isA<StateError>()),
      );
    });

    test('deleteAccount throws when nobody is authenticated', () async {
      final service = AuthService(auth: MockFirebaseAuth(signedIn: false));

      await expectLater(service.deleteAccount(), throwsA(isA<StateError>()));
    });

    test('updateAvatar throws when nobody is authenticated', () async {
      final service = AuthService(auth: MockFirebaseAuth(signedIn: false));

      await expectLater(
        service.updateAvatar('blue'),
        throwsA(isA<StateError>()),
      );
    });

    test('reauthenticate throws when nobody is authenticated', () async {
      final service = AuthService(auth: MockFirebaseAuth(signedIn: false));

      await expectLater(
        service.reauthenticate('password123'),
        throwsA(isA<StateError>()),
      );
    });
  });
}
