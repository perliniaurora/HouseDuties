import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class HomeGreetingBanner extends StatelessWidget {
  final String name;
  final String? groupName;
  final DateTime now;

  const HomeGreetingBanner({
    super.key,
    required this.name,
    required this.groupName,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 18
        ? 'Good afternoon'
        : 'Good evening';
    final firstName = name.trim().split(RegExp(r'\s+')).first;
    final secondary = colors.onPrimary.withValues(alpha: 0.8);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.primary,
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
              color: colors.onPrimary,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Divider(color: colors.onPrimary.withValues(alpha: 0.25)),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.home_outlined, color: colors.onPrimary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Active group', style: TextStyle(color: secondary)),
                    Text(
                      groupName ?? 'No group selected',
                      style: TextStyle(
                        color: colors.onPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
