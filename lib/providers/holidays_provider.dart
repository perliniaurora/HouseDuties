import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/holiday_api.dart';

final holidayServiceProvider = Provider<HolidayService>((ref) {
  return HolidayService();
});

final italianHolidaysProvider = FutureProvider.autoDispose
    .family<Map<String, String>, int>((ref, year) {
      return ref.watch(holidayServiceProvider).forYear(year);
    });
