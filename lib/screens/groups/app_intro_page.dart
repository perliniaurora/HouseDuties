import 'package:flutter/material.dart';

import '../../widgets/adaptive_layout.dart';

class AppIntroPage extends StatelessWidget {
  final VoidCallback onContinue;

  const AppIntroPage({super.key, required this.onContinue});

  static const _features = <(IconData, String, String)>[
    (
      Icons.checklist_outlined,
      'Cleaning tasks by room',
      'Create custom tasks or start with suggested tasks for your rooms.',
    ),
    (
      Icons.calendar_month_outlined,
      'Smart cleaning shifts',
      'Generate balanced shifts, track absences, and request swaps.',
    ),
    (
      Icons.wb_cloudy_outlined,
      'Weather',
      'Check the forecast to plan outdoor chores and laundry.',
    ),
    (
      Icons.shopping_cart_outlined,
      'To buy & balances',
      'Share shopping lists, record purchases, split costs and track repayments.',
    ),
    (
      Icons.home_outlined,
      'Your household',
      'Invite roommates by ID or QR code, see availability and recent activity.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = scheme.primary;
    final onAccent = scheme.onPrimary;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: AdaptiveContent(
          maxWidth: AdaptiveLayout.formMaxWidth,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // TITLE & SUBTITLE
                      Text(
                        'HouseDuties',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.5,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Everything your apartment needs to stay organized without friction.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          height: 1.45,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 28),

                      // FEATURE CARDS
                      for (var i = 0; i < _features.length; i++) ...[
                        _FeatureTile(
                          icon: _features[i].$1,
                          title: _features[i].$2,
                          subtitle: _features[i].$3,
                          accent: i.isOdd
                              ? scheme.onSecondaryContainer
                              : accent,
                        ),
                        if (i != _features.length - 1)
                          const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
              ),

              // BOTTOM CTA
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onContinue,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: onAccent,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Get started',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;

  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.35,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
