import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/account_profile.dart';
import 'service_providers.dart';

class AccountProfileNotifier extends Notifier<AccountProfile> {
  @override
  AccountProfile build() {
    final storage = ref.watch(storageProvider);

    listenSelf((previous, next) {
      storage.write('accountProfile', next.toJson());
    });

    final saved = storage.read('accountProfile');
    if (saved is Map<String, dynamic>) {
      return AccountProfile.fromJson(saved);
    }

    return const AccountProfile();
  }

  void updateProfile(String name, String email, {String? avatarCode}) {
    state = AccountProfile(
      name: name.trim(),
      email: email.trim(),
      avatarCode: avatarCode ?? state.avatarCode,
    );
  }
}

final accountProfileProvider =
    NotifierProvider<AccountProfileNotifier, AccountProfile>(
      AccountProfileNotifier.new,
    );
