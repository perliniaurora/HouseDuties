import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/home_groups_state.dart';
import '../../providers.dart' show HomeGroup;
import 'group_setup_page.dart';
import '../../widgets/adaptive_layout.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  final GroupSyncStatus status;
  final int initialPage;
  final VoidCallback? onContinueFromFeatures;
  final ValueChanged<HomeGroup>? onGroupSelected;

  const OnboardingPage({
    super.key,
    required this.status,
    this.initialPage = 0,
    this.onContinueFromFeatures,
    this.onGroupSelected,
  });

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  late final PageController _controller;
  late int _pageIndex;

  static const _features = <(IconData, String, String)>[
    (
      Icons.calendar_month_outlined,
      'Smart cleaning shifts',
      'Auto-generate balanced shifts, track absences, and request swaps.',
    ),
    (
      Icons.shopping_cart_outlined,
      'To buy & balances',
      'Shared shopping list, purchase history, and clear roommate splits.',
    ),
    (
      Icons.dashboard_outlined,
      'Daily home digest',
      'Today’s shifts, weather, absences, and expenses at a glance.',
    ),
    (
      Icons.qr_code_2_outlined,
      'Instant group sync',
      'Invite roommates with a shared ID or QR code in real time.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageIndex = widget.initialPage.clamp(0, 1);
    _controller = PageController(initialPage: _pageIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: PageView(
          controller: _controller,
          physics: const NeverScrollableScrollPhysics(),
          onPageChanged: (index) => setState(() => _pageIndex = index),
          children: [
            _buildFeaturesPage(context, scheme),
            GroupSetupPage(
              status: widget.status,
              onGroupSelected: widget.onGroupSelected,
            ),
          ],
        ),
      ),
      bottomNavigationBar: _pageIndex == 0
          ? SafeArea(
              child: AdaptiveContent(
                maxWidth: AdaptiveLayout.formMaxWidth,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: FilledButton(
                    onPressed: () {
                      widget.onContinueFromFeatures?.call();
                      _controller.nextPage(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                      );
                    },
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Continue to group setup'),
                  ),
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildFeaturesPage(BuildContext context, ColorScheme scheme) {
    return AdaptiveContent(
      maxWidth: AdaptiveLayout.formMaxWidth,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'HouseDuties',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: scheme.onSurface,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Everything your apartment needs to stay organized without friction.',
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 28),
                      for (final (icon, title, subtitle) in _features) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                icon,
                                color: scheme.primary,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '• $title',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    subtitle,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                      ],
                      const Spacer(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _Dot(active: _pageIndex == 0),
                          const SizedBox(width: 8),
                          _Dot(active: _pageIndex == 1),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final bool active;
  const _Dot({required this.active});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: active ? 20 : 8,
      height: 8,
      decoration: BoxDecoration(
        color: active ? scheme.primary : scheme.outlineVariant,
        borderRadius: BorderRadius.circular(99),
      ),
    );
  }
}
