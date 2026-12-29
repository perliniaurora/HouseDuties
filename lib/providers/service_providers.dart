import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/notifications.dart';
import '../services/storage.dart';
import '../services/sync_service.dart';
import '../services/weather_forecast_cache.dart';

final storageProvider = Provider<AppStorage>((ref) {
  throw UnimplementedError('storageProvider is set in main()');
});


final syncServiceProvider = Provider<GroupSyncService>((ref) {
  return GroupSyncService();
});


final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(),
);

final weatherForecastCacheProvider = Provider<WeatherForecastCache>(
  (ref) => WeatherForecastCache(),
);
