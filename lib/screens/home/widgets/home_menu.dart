import 'package:flutter/material.dart';

class HomeMenu extends StatelessWidget {
  final VoidCallback onOpenAccount;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenGroups;

  const HomeMenu({
    super.key,
    required this.onOpenAccount,
    required this.onOpenNotifications,
    required this.onOpenGroups,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              child: Text(
                'HouseDuties',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: const Text('Account'),
              onTap: () {
                Navigator.pop(context);
                onOpenAccount();
              },
            ),
            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: const Text('Notifications'),
              onTap: () {
                Navigator.pop(context);
                onOpenNotifications();
              },
            ),
            ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: const Text('Groups'),
              onTap: () {
                Navigator.pop(context);
                onOpenGroups();
              },
            ),
          ],
        ),
      ),
    );
  }
}
