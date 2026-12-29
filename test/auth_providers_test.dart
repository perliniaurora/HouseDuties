import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:house_duties/providers/auth_providers.dart';
import 'package:house_duties/services/auth_service.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';

void main() {
  test('authServiceProvider returns the overridden service', () {
    final service = AuthService(
      auth: MockFirebaseAuth(signedIn: false),
    );

    final container = ProviderContainer(
      overrides: [
        authServiceProvider.overrideWithValue(service),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(authServiceProvider), same(service));
  });
}