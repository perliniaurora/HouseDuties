import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/profile_sharing_service.dart';
import 'auth_providers.dart';
import 'service_providers.dart';
import 'session_providers.dart';

final profileSharingProvider = Provider<ProfileSharingService>((ref) {
  final service = ProfileSharingService(
    auth: ref.watch(authServiceProvider),
    sync: ref.watch(syncServiceProvider),
    uid: ref.watch(currentUserIdProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});
