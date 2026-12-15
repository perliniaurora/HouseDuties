import 'package:flutter_riverpod/flutter_riverpod.dart';


// Current authenticated user info injected per session
final currentUserIdProvider = Provider<String>((ref) {
  throw UnimplementedError('currentUserIdProvider is set in main()');
});

final currentUserDisplayNameProvider = Provider<String>((ref) {
  return '';
});
