import 'package:firebase_auth/firebase_auth.dart';


class AuthService {
  final FirebaseAuth _auth;

  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;


  User? get currentUser => _auth.currentUser;


  Stream<User?> get userChanges => _auth.userChanges();


  Future<UserCredential> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    await credential.user!.updateDisplayName(name.trim());

    return credential;
  }


  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    return await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }


  Future<void> updateName(String name) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('No authenticated user.');
    }

    await user.updateDisplayName(name.trim());
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }


  Future<void> logout() async {
    await _auth.signOut();
  }

  Future<void> reauthenticate(String currentPassword) async {
    final user = currentUser;
    if (user == null || user.email == null || user.email!.isEmpty) {
      throw StateError('No authenticated user with email.');
    }

    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: currentPassword,
    );

    await user.reauthenticateWithCredential(credential);
  }

  Future<void> updatePassword(String newPassword) async {
    final user = currentUser;
    if (user == null) {
      throw StateError('No authenticated user.');
    }

    await user.updatePassword(newPassword);
  }

  Future<void> deleteAccount() async {
    final user = currentUser;
    if (user == null) {
      throw StateError('No authenticated user.');
    }

    await user.delete();
  }

  Future<void> updateAvatar(String? avatarCode) async {
    final user = currentUser;
    if (user == null) {
      throw StateError('No authenticated user.');
    }

    await user.updatePhotoURL(avatarCode);
    await user.reload();
  }
}
