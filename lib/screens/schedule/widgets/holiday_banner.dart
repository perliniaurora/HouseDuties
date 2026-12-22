import 'package:flutter/material.dart';

class HolidayBanner extends StatelessWidget {
  final String? holidayName;
  final bool unavailable;

  const HolidayBanner({super.key, this.holidayName, this.unavailable = false});

  @override
  Widget build(BuildContext context) {
    final name = holidayName;
    if (name == null && !unavailable) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.secondary.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(
            unavailable ? Icons.info_outline : Icons.event_outlined,
            color: scheme.onSecondaryContainer,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name != null
                  ? 'Italian public holiday: $name. Consider another day.'
                  : 'Holiday information unavailable. Shifts can still be saved.',
              style: TextStyle(color: scheme.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}
