import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/home_group.dart';
import '../../providers/account_profile_provider.dart';
import '../../providers/session_providers.dart';
import 'widgets/home_greeting_banner.dart';
import 'widgets/household_card.dart';
import 'widgets/house_activity_card.dart';
import 'widgets/pending_shift_requests.dart';

class HomePage extends ConsumerStatefulWidget {
  final HomeGroup? activeGroup;
  final ScrollController scrollController;

  const HomePage({
    super.key,
    required this.activeGroup,
    required this.scrollController,
  });

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final profileName = ref.watch(accountProfileProvider).name.trim();
    final name = profileName.isNotEmpty
        ? profileName
        : ref.watch(currentUserDisplayNameProvider);
    final group = widget.activeGroup;

    // Keep the green accent confined to Home until the app-wide palette is chosen.
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final homeTheme = theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        primary: dark ? const Color(0xFFA8D4B8) : const Color(0xFF305343),
        onPrimary: dark ? const Color(0xFF143526) : Colors.white,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: dark
              ? const Color(0xFFA8D4B8)
              : const Color(0xFF305343),
          foregroundColor: dark ? const Color(0xFF143526) : Colors.white,
        ),
      ),
    );
    return Theme(
      data: homeTheme,
      child: Scrollbar(
        controller: widget.scrollController,
        child: ListView(
          key: const PageStorageKey<String>('home-scroll'),
          controller: widget.scrollController,
          primary: false,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
          children: [
            HomeGreetingBanner(name: name, groupName: group?.name, now: now),
            if (group == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('Select a group from the menu.'),
              )
            else ...[
              const _SectionTitle('Our household'),
              HouseholdCard(groupId: group.id, today: now),
              const SizedBox(height: 20),
              PendingShiftRequests(
                key: ValueKey('requests-${group.id}'),
                groupId: group.id,
              ),
              const _SectionTitle('House activity'),
              HouseActivityCard(
                key: ValueKey('activity-${group.id}'),
                groupId: group.id,
                now: now,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
    );
  }
}
