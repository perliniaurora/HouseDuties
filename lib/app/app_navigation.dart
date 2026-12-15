import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/home_groups_provider.dart';
import '../screens/account/account_page.dart';
import '../screens/groups/groups_page.dart';
import '../screens/activities/activities_page.dart';
import 'app_theme.dart';

class MyHomePage extends ConsumerStatefulWidget {
  const MyHomePage({super.key});

  @override
  ConsumerState<MyHomePage> createState() =>
      _MyHomePageState();
}

class _MyHomePageState
    extends ConsumerState<MyHomePage> {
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
      backgroundColor: AppTheme.creamBg,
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
        decoration: const BoxDecoration(
          color: Color(0xFFEDE8DF),
          border: Border(
            top: BorderSide(color: AppTheme.cardBorder),
          ),
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            indicatorColor: AppTheme.sageAccent,
            selectedIndex: selectedIndex,
            onDestinationSelected: (index) {
              setState(() {
                selectedIndex = index;
              });
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.checklist_outlined),
                selectedIcon: Icon(Icons.checklist, color: Colors.white),
                label: 'Activities',
              ),
              NavigationDestination(
                icon: Icon(Icons.groups_outlined),
                selectedIcon: Icon(Icons.groups, color: Colors.white),
                label: 'Groups',
              ),
              NavigationDestination(
                icon: Icon(Icons.account_circle_outlined),
                selectedIcon: Icon(Icons.account_circle, color: Colors.white),
                label: 'Account',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
