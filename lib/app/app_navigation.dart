import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/home_groups_provider.dart';
import '../screens/account/account_page.dart';
import '../screens/groups/groups_page.dart';
import '../screens/activities/activities_page.dart';

class MyHomePage extends ConsumerStatefulWidget {
  const MyHomePage({super.key});

  @override
  ConsumerState<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends ConsumerState<MyHomePage> {
  int selectedIndex = 0;

  final ScrollController _activitiesController = ScrollController();

  @override
  void dispose() {
    _activitiesController.dispose();
    super.dispose();
  }

  void openGroups() {
    setState(() {
      selectedIndex = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final groupsState = ref.watch(homeGroupsProvider);
    final activeGroup = groupsState.activeGroup;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: selectedIndex,
          children: [
            ActivitiesPage(
              activeGroup: activeGroup,
              onOpenGroups: openGroups,
              scrollController: _activitiesController,
            ),
            const GroupsPage(),
            const AccountPage(),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          border: Border(
            top: BorderSide(color: Theme.of(context).dividerColor),
          ),
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            indicatorColor: Theme.of(context).colorScheme.primary,
            selectedIndex: selectedIndex,
            onDestinationSelected: (index) {
              setState(() {
                selectedIndex = index;
              });
            },
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.checklist_outlined),
                selectedIcon: Icon(
                  Icons.checklist,
                  color: Theme.of(context).colorScheme.onPrimary,
                ),
                label: 'Activities',
              ),
              NavigationDestination(
                icon: const Icon(Icons.groups_outlined),
                selectedIcon: Icon(
                  Icons.groups,
                  color: Theme.of(context).colorScheme.onPrimary,
                ),
                label: 'Groups',
              ),
              NavigationDestination(
                icon: const Icon(Icons.account_circle_outlined),
                selectedIcon: Icon(
                  Icons.account_circle,
                  color: Theme.of(context).colorScheme.onPrimary,
                ),
                label: 'Account',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
