

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../constants/design_tokens.dart';
import '../../models/home_group.dart';
import '../../providers.dart';
import '../../providers/group_absences_provider.dart';
import '../../utils/schedule_dates.dart';
import 'widgets/pending_shift_requests.dart';

class _TileData {
  final IconData icon;
  final Color accent;
  final String value;
  final String label;

  const _TileData({
    required this.icon,
    required this.accent,
    required this.value,
    required this.label,
  });
}

class HomePage extends ConsumerWidget {
  final HomeGroup? activeGroup;
  final VoidCallback onOpenGroups;
  final VoidCallback onOpenTasks;
  final VoidCallback onOpenSchedule;
  final VoidCallback onOpenShopping;
  final VoidCallback onOpenWeather;
  final ScrollController scrollController;

  /// Riepilogo opzionale meteo / temperatura corrente (es. "12°C • Cloudy").
  final String? weatherSummary;
  final String? weatherDetail;
  final IconData? weatherIcon;
  final bool weatherAlert;

  /// Numero di saldi in sospeso (da shopping_repayments_provider.dart).
  final int pendingBalancesCount;

  const HomePage({
    super.key,
    required this.activeGroup,
    required this.onOpenGroups,
    required this.onOpenTasks,
    required this.onOpenSchedule,
    required this.onOpenShopping,
    required this.onOpenWeather,
    required this.scrollController,
    this.weatherSummary,
    this.weatherDetail,
    this.weatherIcon,
    this.weatherAlert = false,
    this.pendingBalancesCount = 0,
  });

  List<String> _absentNamesToday(
    WidgetRef ref,
    HomeGroup group,
    String todayKey,
  ) {
    final absences =
        ref.watch(groupAbsencesProvider).asData?.value ??
        const <String, Set<String>>{};
    final absentUids = absences[todayKey];
    if (absentUids == null || absentUids.isEmpty) return const <String>[];

    final members =
        ref.watch(groupMembersProvider)[group.id] ?? const <GroupMember>[];
    final nameByUid = <String, String>{
      for (final m in members) m.uid.trim(): m.name.trim(),
    };

    final names = <String>[
      for (final rawUid in absentUids)
        if (rawUid.trim().isNotEmpty)
          (nameByUid[rawUid.trim()]?.isNotEmpty == true)
              ? nameByUid[rawUid.trim()]!
              : rawUid.trim(),
    ];
    names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return names;
  }

  List<_TileData> _buildTiles(
    BuildContext context,
    WidgetRef ref,
    HomeGroup group,
    String todayKey,
  ) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shoppingColor = isDark ? AppColors.darkSuccess : AppColors.success;
    final weatherColor = isDark ? AppColors.darkWarning : AppColors.warning;

    // 1. METEO CORRENTE
    final hasWeatherText =
        weatherSummary != null && weatherSummary!.trim().isNotEmpty;
    final weatherTile = _TileData(
      icon: weatherIcon ??
          (weatherAlert
              ? Icons.umbrella_outlined
              : Icons.wb_sunny_outlined),
      accent: weatherColor,
      value: hasWeatherText
          ? weatherSummary!
          : (weatherAlert ? 'Grab an umbrella!' : 'Nice & bright'),
      label: weatherDetail ?? 'Sky check',
    );

    // 2. BILANCIO SOLDI / SALDI
    final balancesTile = _TileData(
      icon: pendingBalancesCount > 0
          ? Icons.receipt_long_outlined
          : Icons.favorite_border,
      accent: pendingBalancesCount > 0 ? colors.error : shoppingColor,
      value: pendingBalancesCount > 0
          ? (pendingBalancesCount == 1
              ? '1 IOUs open'
              : '$pendingBalancesCount IOUs open')
          : 'All square!',
      label: 'Money vibes',
    );

    // 3. ASSENZE DI OGGI
    final absentToday = _absentNamesToday(ref, group, todayKey);
    final absencesTile = _TileData(
      icon: absentToday.isNotEmpty
          ? Icons.flight_takeoff_outlined
          : Icons.sentiment_satisfied_alt_outlined,
      accent: absentToday.isNotEmpty ? colors.secondary : colors.primary,
      value: absentToday.isNotEmpty
          ? (absentToday.length == 1
              ? '${absentToday.first} away'
              : '${absentToday.length} away')
          : 'Everyone\'s in',
      label: absentToday.isNotEmpty ? 'Missing today' : 'Full house',
    );

    // 4. TURNI DI OGGI
    final scheduleMap =
        ref.watch(calendarScheduleProvider)[group.id]?.asData?.value ??
        const <String, List<CleaningShift>>{};
    final todayShifts = scheduleMap[todayKey] ?? const <CleaningShift>[];
    final pendingShifts = todayShifts.where((s) => !s.isCompleted).toList();

    final shiftsTile = _TileData(
      icon: pendingShifts.isNotEmpty
          ? Icons.cleaning_services_outlined
          : (todayShifts.isEmpty
              ? Icons.weekend_outlined
              : Icons.celebration_outlined),
      accent: pendingShifts.isNotEmpty ? colors.primary : shoppingColor,
      value: pendingShifts.isNotEmpty
          ? (pendingShifts.length == 1
              ? pendingShifts.first.room
              : '${pendingShifts.length} left')
          : (todayShifts.isEmpty ? 'Free day' : 'All done!'),
      label: "Today's shifts",
    );

    // 5. SPESA
    final shoppingItems =
        ref.watch(shoppingListProvider)[group] ?? const [];
    final toBuyCount = shoppingItems.where((item) => !item.isBought).length;
    final shoppingTile = _TileData(
      icon: toBuyCount > 0
          ? Icons.local_grocery_store_outlined
          : Icons.check_circle_outline,
      accent: toBuyCount > 0 ? shoppingColor : colors.primary,
      value: toBuyCount > 0
          ? (toBuyCount == 1 ? '1 treat left' : '$toBuyCount treats left')
          : 'Cart is empty',
      label: 'To buy',
    );

    // 6. TASK & STANZE
    final tasksByRoom =
        ref.watch(cleaningTasksProvider)[group] ??
        const <String, List<CleaningTask>>{};
    final taskCount = tasksByRoom.values.fold<int>(
      0,
      (sum, list) => sum + list.length,
    );
    final tasksTile = _TileData(
      icon: Icons.home_work_outlined,
      accent: colors.primary,
      value: taskCount == 0
          ? 'Spic & span'
          : (taskCount == 1 ? '1 tiny chore' : '$taskCount chores'),
      label: tasksByRoom.isEmpty
          ? 'No rooms yet'
          : '${tasksByRoom.length} cozy rooms',
    );

    return [
      weatherTile,
      balancesTile,
      absencesTile,
      shiftsTile,
      shoppingTile,
      tasksTile,
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final today = ScheduleDates.dateOnly(DateTime.now());
    final todayKey = ScheduleDates.key(today);
    final formattedToday = DateFormat('EEEE, d MMMM', 'en_US').format(today);

    final tiles = activeGroup == null
        ? const <_TileData>[]
        : _buildTiles(context, ref, activeGroup!, todayKey);

    return Column(
      children: [
        Expanded(
          child: Scrollbar(
            controller: scrollController,
            thumbVisibility: true,
            interactive: true,
            child: ListView(
              key: const PageStorageKey<String>('home-scroll'),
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
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$formattedToday · Little daily pulse',
                  style: TextStyle(
                    fontSize: 15,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),

                // --- UNICO ELEMENTO CLICCABILE: BANNER GRUPPO ATTIVO ---
                Material(
                  color: colors.primary,
                  elevation: 3,
                  shadowColor: colors.primary.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: onOpenGroups,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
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
                              size: 28,
                              color: colors.onPrimary,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  activeGroup == null
                                      ? 'Pick your nest'
                                      : activeGroup!.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 19,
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
                                        size: 13,
                                        color: colors.onPrimary.withValues(
                                          alpha: 0.8,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          activeGroup!.location,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: colors.onPrimary.withValues(
                                              alpha: 0.8,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: colors.onPrimary.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  activeGroup == null ? 'Select' : 'Switch',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: colors.onPrimary,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.swap_horiz,
                                  size: 15,
                                  color: colors.onPrimary,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                if (activeGroup == null)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Text(
                      'Choose a home above to peek at today\'s weather, balances, absences and chores.',
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  )
                else ...[
                  PendingShiftRequests(groupId: activeGroup!.id),
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.only(left: 2, bottom: 12),
                    child: Text(
                      'At a glance',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  GridView.builder(
                    primary: false,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: tiles.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 1.48,
                        ),
                    itemBuilder: (context, index) {
                      return _InfoTile(data: tiles[index]);
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Tile puramente informativa (piatta, bordo leggero, non cliccabile).
class _InfoTile extends StatelessWidget {
  final _TileData data;

  const _InfoTile({required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          data.accent.withValues(alpha: 0.045),
          theme.cardColor,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: data.accent.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: data.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(data.icon, size: 16, color: data.accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          Text(
            data.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}