
import 'package:flutter/material.dart';
import 'screens/cleaning_tasks_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'HouseDuties',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const MyHomePage(),
    );
  }
}

class MyHomePage extends StatelessWidget {
  const MyHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('HouseDuties'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Welcome home!',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text('Organize your shared home in one place.'),
          const SizedBox(height: 24),

          Card(
            child: ListTile(
              leading: const Icon(Icons.cleaning_services_outlined),
              title: const Text('Cleaning Tasks'),
              subtitle: const Text('Manage tasks by room'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const CleaningTasksPage(),
                  ),
                );
              },
            ),
          ),

          const Card(
            child: ListTile(
              leading: Icon(Icons.calendar_month_outlined),
              title: Text('Weekly Schedule'),
              subtitle: Text('Organize cleaning shifts'),
              trailing: Icon(Icons.chevron_right),
            ),
          ),

          const Card(
            child: ListTile(
              leading: Icon(Icons.shopping_cart_outlined),
              title: Text('Shopping List'),
              subtitle: Text('Keep track of shared groceries'),
              trailing: Icon(Icons.chevron_right),
            ),
          ),

          const Card(
            child: ListTile(
              leading: Icon(Icons.cloud_outlined),
              title: Text('Weather'),
              subtitle: Text('Check the forecast for your home'),
              trailing: Icon(Icons.chevron_right),
            ),
          ),
        ],
      ),
    );
  }
}
