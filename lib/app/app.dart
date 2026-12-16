import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'app_scroll_behavior.dart';
import 'app_navigation.dart';

class MyApp extends StatelessWidget {
  final Widget home;

  const MyApp({super.key, this.home = const MyHomePage()});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      scrollBehavior: const AppScrollBehavior(),
      title: 'HouseDuties',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: home,
    );
  }
}
