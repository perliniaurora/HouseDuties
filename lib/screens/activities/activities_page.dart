import 'package:flutter/material.dart';

import '../../models/home_group.dart';
import '../../constants/design_tokens.dart';
import '../cleaning/cleaning_tasks_page.dart';
import '../schedule/weekly_schedule_page.dart';
import '../shopping/shopping_list_page.dart';
import '../weather/weather_page.dart';
import 'widgets/section_card.dart';

class ActivitiesPage extends StatelessWidget {
  final HomeGroup? activeGroup;
  final VoidCallback onOpenGroups;
  final ScrollController scrollController;

  const ActivitiesPage({
    super.key,
    required this.activeGroup,
    required this.onOpenGroups,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shoppingColor = isDark ? AppColors.darkSuccess : AppColors.success;
    final weatherColor = isDark ? AppColors.darkWarning : AppColors.warning;
    return Column(
      children: [
        // TOP BAR FISSA
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Text(
            'HouseDuties',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: colors.onSurface,
            ),
          ),
        ),

        // CONTENUTO SCORREVOLE
        Expanded(
          child: Scrollbar(
            controller: scrollController,
            thumbVisibility: true,
            interactive: true,
            child: ListView(
              controller: scrollController,
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
              children: [
                Text(
                  'Welcome home!',
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Organize your shared home in one place.',
                  style: TextStyle(
                    fontSize: 17,
                    color: colors.onSurfaceVariant,
                  ),
                ),

                const SizedBox(height: 22),

                // ACTIVE GROUP BANNER
                Card(
                  color: colors.primary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: onOpenGroups,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: colors.onPrimary.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              activeGroup == null
                                  ? Icons.add_home_outlined
                                  : Icons.home_outlined,
                              size: 32,
                              color: colors.onPrimary,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.onPrimary.withValues(
                                          alpha: 0.2,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        activeGroup == null
                                            ? 'NO GROUP SELECTED'
                                            : 'ACTIVE GROUP',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.5,
                                          color: colors.onPrimary,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Icon(
                                      Icons.swap_horiz,
                                      size: 18,
                                      color: colors.onPrimary.withValues(
                                        alpha: 0.75,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  activeGroup == null
                                      ? 'Choose a home group'
                                      : activeGroup!.name,
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: colors.onPrimary,
                                  ),
                                ),
                                if (activeGroup != null) ...[
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_on_outlined,
                                        size: 14,
                                        color: colors.onPrimary.withValues(
                                          alpha: 0.75,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          activeGroup!.location,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: colors.onPrimary.withValues(
                                              alpha: 0.75,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Text(
                                  activeGroup == null
                                      ? 'Tap here to select or create a group. All sections below depend on your active home.'
                                      : 'Sections below show tasks, shifts, supplies and weather for this group. Tap to switch.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.3,
                                    color: colors.onPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 26),

                Text(
                  'Sections',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface,
                  ),
                ),

                const SizedBox(height: 14),

                GridView.count(
                  primary: false,
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 0.92,
                  children: [
                    // CLEANING TASKS
                    SectionCard(
                      icon: Icons.cleaning_services_outlined,
                      iconColor: colors.primary,
                      badgeText: 'By room',
                      badgeColor: colors.primary.withValues(alpha: 0.14),
                      title: 'Cleaning Tasks',
                      subtitle: 'Manage tasks by room',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const CleaningTasksPage(),
                          ),
                        );
                      },
                    ),

                    // WEEKLY SCHEDULE
                    SectionCard(
                      icon: Icons.calendar_month_outlined,
                      iconColor: colors.secondary,
                      badgeText: 'Shifts',
                      badgeColor: colors.secondary.withValues(alpha: 0.14),
                      title: 'Weekly Schedule',
                      subtitle: 'Organize cleaning shifts',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const WeeklySchedulePage(),
                          ),
                        );
                      },
                    ),

                    // SHOPPING LIST
                    SectionCard(
                      icon: Icons.shopping_cart_outlined,
                      iconColor: shoppingColor,
                      badgeText: 'Supplies',
                      badgeColor: shoppingColor.withValues(alpha: 0.14),
                      title: 'Shopping List',
                      subtitle: 'Track shared cleaning supplies',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ShoppingListPage(),
                          ),
                        );
                      },
                    ),

                    // WEATHER
                    SectionCard(
                      icon: Icons.wb_cloudy_outlined,
                      iconColor: weatherColor,
                      badgeText: 'Forecast',
                      badgeColor: weatherColor.withValues(alpha: 0.14),
                      title: 'Weather',
                      subtitle: 'Forecast for your home',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => WeatherPage(
                              location: activeGroup?.location ?? '',
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
