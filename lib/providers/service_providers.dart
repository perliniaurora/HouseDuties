import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/notifications.dart';
import '../services/storage.dart';
import '../services/sync_service.dart';

// LAB 5 - Storage provider
final storageProvider = Provider<AppStorage>((ref) {
  throw UnimplementedError('storageProvider is set in main()');
});

// Firestore sync service provider
final syncServiceProvider = Provider<GroupSyncService>((ref) {
  return GroupSyncService();
});

// LAB 5 - Notifications service
final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(),
);
