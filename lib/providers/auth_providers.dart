import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/auth_service.dart';

// Provides the authentication service to the application.
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

// Listens to authentication and user profile changes.
final authStateProvider = StreamProvider<User?>((ref) {
  final authService = ref.watch(authServiceProvider);

  return authService.userChanges;
});
