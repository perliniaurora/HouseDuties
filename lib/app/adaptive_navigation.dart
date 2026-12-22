import 'package:flutter/material.dart';

import '../widgets/adaptive_layout.dart';

/// Retain the five original destinations and their selected index on both
/// navigation surfaces. Changing window size does not remount the page.
class AdaptiveNavigationScaffold extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget page;
  final PreferredSizeWidget? appBar;
  final Widget? drawer;

  const AdaptiveNavigationScaffold({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.page,
    this.appBar,
    this.drawer,
  });

  static const _destinations = <(IconData, IconData, String)>[
    (Icons.home_outlined, Icons.home, 'Home'),
    (Icons.checklist_outlined, Icons.checklist, 'Tasks'),
    (Icons.calendar_month_outlined, Icons.calendar_month, 'Schedule'),
    (Icons.wb_cloudy_outlined, Icons.wb_cloudy, 'Weather'),
    (Icons.shopping_cart_outlined, Icons.shopping_cart, 'To buy'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= AdaptiveLayout.railBreakpoint;
        Widget selectedIcon(IconData icon) =>
            Icon(icon, color: scheme.onPrimary);

        return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          appBar: appBar,
          drawer: drawer,
          body: SafeArea(
            bottom: useRail,
            child: Row(
              children: [
                if (useRail) ...[
                  PrimaryScrollController.none(
                    child: NavigationRail(
                      backgroundColor: theme.cardColor,
                      selectedIndex: selectedIndex,
                      onDestinationSelected: onDestinationSelected,
                      labelType: NavigationRailLabelType.all,
                      scrollable: true,
                      useIndicator: true,
                      indicatorColor: scheme.primary,
                      minWidth: 88,
                      destinations: [
                        for (final (icon, activeIcon, label) in _destinations)
                          NavigationRailDestination(
                            icon: Icon(icon),
                            selectedIcon: selectedIcon(activeIcon),
                            label: Text(label),
                          ),
                      ],
                    ),
                  ),
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: theme.dividerColor,
                  ),
                ],
                Expanded(key: const ValueKey('active-page'), child: page),
              ],
            ),
          ),
          bottomNavigationBar: useRail
              ? null
              : Container(
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    border: Border(top: BorderSide(color: theme.dividerColor)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: NavigationBar(
                      backgroundColor: Colors.transparent,
                      elevation: 0,
                      indicatorColor: scheme.primary,
                      selectedIndex: selectedIndex,
                      onDestinationSelected: onDestinationSelected,
                      destinations: [
                        for (final (icon, activeIcon, label) in _destinations)
                          NavigationDestination(
                            icon: Icon(icon),
                            selectedIcon: selectedIcon(activeIcon),
                            label: label,
                          ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}
