


import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'firebase_options.dart';
import 'auth/auth_gate.dart';
import 'app/app.dart';
import 'app/app_navigation.dart';
import 'services/intro_preferences.dart';

const bool useFirebaseEmulators =
    bool.fromEnvironment('USE_FIREBASE_EMULATORS');

const String firebaseEmulatorHost = String.fromEnvironment(
  'FIREBASE_EMULATOR_HOST',
  defaultValue: '127.0.0.1',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeDateFormatting('it_IT', null);

  final defaultOptions = DefaultFirebaseOptions.currentPlatform;

  final firebaseOptions = useFirebaseEmulators
      ? FirebaseOptions(
          apiKey: defaultOptions.apiKey,
          appId: defaultOptions.appId,
          messagingSenderId: defaultOptions.messagingSenderId,
          projectId: 'demo-houseduties',
          storageBucket: defaultOptions.storageBucket,
          iosBundleId: defaultOptions.iosBundleId,
        )
      : defaultOptions;

  await Firebase.initializeApp(options: firebaseOptions);

  if (useFirebaseEmulators) {
    await FirebaseAuth.instance.useAuthEmulator(
      firebaseEmulatorHost,
      9099,
    );

    FirebaseFirestore.instance.useFirestoreEmulator(
      firebaseEmulatorHost,
      8080,
    );
  }

  final introPreferences = await IntroPreferences.open();

  runApp(
    ProviderScope(
      retry: (retryCount, error) => null,
      child: AuthGate(
        introPreferences: introPreferences,
        appBuilder: (authOrHome) => MyApp(home: authOrHome),
        home: const MyHomePage(),
      ),
    ),
  );
}