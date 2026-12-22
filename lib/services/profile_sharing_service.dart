import 'auth_service.dart';
import 'sync_service.dart';

class ProfileSharingService {
  final AuthService auth;
  final GroupSyncService sync;
  final String uid;
  Future<void> _queue = Future<void>.value();
  bool _disposed = false;

  ProfileSharingService({
    required this.auth,
    required this.sync,
    required this.uid,
  });

  void dispose() => _disposed = true;

  bool get _active => !_disposed && auth.currentUser?.uid == uid;

  Future<void> publish() {
    final next = _queue.then((_) async {
      if (!_active) return;
      // A newer change made on another device must not be overwritten by
      // the cached Firebase Auth user on this device.
      await auth.currentUser!.reload();
      if (!_active) return;
      final user = auth.currentUser!;
      await sync.publishMemberProfile(
        uid: uid,
        name: user.displayName ?? '',
        avatarCode: user.photoURL,
        sessionActive: () => _active,
      );
    });
    _queue = next.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return next;
  }
}
