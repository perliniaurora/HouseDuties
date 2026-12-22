import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../constants/design_tokens.dart';

class HomeGreetingBanner extends StatelessWidget {
  final String name;
  final String? groupName;
  final DateTime now;
  final VoidCallback? onSwitch;

  const HomeGreetingBanner({
    super.key,
    required this.name,
    required this.groupName,
    required this.now,
    this.onSwitch,
  });

  @override
  Widget build(BuildContext context) {
    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 18
        ? 'Good afternoon'
        : 'Good evening';
    final firstName = name.trim().split(RegExp(r'\s+')).first;
    const secondary = AppColors.bannerMuted;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.bannerBackground,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            DateFormat('EEEE, d MMMM', 'en_US').format(now),
            style: TextStyle(color: secondary, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Text(
            firstName.isEmpty ? '$greeting!' : '$greeting, $firstName!',
            style: TextStyle(
              color: AppColors.bannerText,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Divider(color: AppColors.bannerText.withValues(alpha: 0.25)),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.home_outlined, color: AppColors.bannerText, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Active group', style: TextStyle(color: secondary)),
                    Text(
                      groupName ?? 'No group selected',
                      style: TextStyle(
                        color: AppColors.bannerText,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (onSwitch != null) ...[
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: onSwitch,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.bannerAction,
                    foregroundColor: AppColors.bannerOnAction,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Switch'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
