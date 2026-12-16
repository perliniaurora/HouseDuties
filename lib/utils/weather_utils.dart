import 'package:flutter/material.dart';

import '../models/weather.dart';

String capitalize(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return trimmed;
  return '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
}

IconData iconForCondition(String rawCondition) {
  final value = rawCondition.toLowerCase();
  if (value.contains('thunder') || value.contains('storm')) {
    return Icons.thunderstorm_outlined;
  }
  if (value.contains('rain') ||
      value.contains('drizzle') ||
      value.contains('shower')) {
    return Icons.water_drop_outlined;
  }
  if (value.contains('snow') || value.contains('sleet')) {
    return Icons.ac_unit_outlined;
  }
  if (value.contains('mist') ||
      value.contains('fog') ||
      value.contains('haze')) {
    return Icons.foggy;
  }
  if (value.contains('clear') || value.contains('sun')) {
    return Icons.wb_sunny_outlined;
  }
  return Icons.cloud_outlined;
}

({IconData icon, String title, String subtitle}) cleaningTip(
  Weather weather,
) {
  final desc = weather.description.toLowerCase();
  final isRainy = desc.contains('rain') ||
      desc.contains('drizzle') ||
      desc.contains('storm') ||
      desc.contains('snow');

  if (isRainy) {
    return (
      icon: Icons.home_outlined,
      title: 'Best for indoor chores',
      subtitle:
          'Rainy conditions — skip windows and balcony, focus on indoor rooms.',
    );
  }

  if (weather.windKmh >= 28) {
    return (
      icon: Icons.air_outlined,
      title: 'Windy outside',
      subtitle:
          'Secure outdoor items and avoid hanging delicate laundry outside.',
    );
  }

  if (weather.humidity >= 80) {
    return (
      icon: Icons.water_outlined,
      title: 'High humidity today',
      subtitle:
          'Floors and laundry may take longer to dry — keep rooms well ventilated.',
    );
  }

  if (weather.temp <= 4) {
    return (
      icon: Icons.ac_unit_outlined,
      title: 'Chilly weather outside',
      subtitle:
          'Cold air — keep openings brief when airing out rooms and prioritize indoor tasks.',
    );
  }

  if (weather.temp >= 32) {
    return (
      icon: Icons.wb_sunny_outlined,
      title: 'Hot day outside',
      subtitle:
          'Avoid peak afternoon heat for outdoor or window chores; tackle them earlier.',
    );
  }

  return (
    icon: Icons.wb_sunny_outlined,
    title: 'Great day for laundry & windows',
    subtitle:
        'Dry weather — ideal for airing out the house, washing windows, or hanging laundry.',
  );
}

bool isSameCalendarDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
