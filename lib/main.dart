
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'firebase_options.dart';
import 'auth/auth_gate.dart';
import 'app/app.dart';
import 'app/app_navigation.dart';
import 'screens/groups/first_launch_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeDateFormatting('it_IT', null);
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(
    ProviderScope(
      retry: (retryCount, error) => null,
      child: AuthGate(
        appBuilder: (authOrHome) => MyApp(
          home: FirstLaunchGate(
            authScreen: authOrHome,
            homeScreen: const MyHomePage(),
          ),
        ),
        home: const MyHomePage(),
      ),
    ),
  );
}