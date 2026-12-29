import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/providers/auth_providers.dart';
import 'package:house_duties/screens/auth/auth_page.dart';
import 'package:house_duties/services/auth_service.dart';

class FakeAuthService extends AuthService {
  FakeAuthService() : super(auth: MockFirebaseAuth(signedIn: false));

  String? lastEmail;
  String? lastName;
  String? lastPassword;
  bool failLogin = false;
  bool failRegister = false;
  bool failReset = false;

  @override
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    lastEmail = email;
    lastPassword = password;
    if (failLogin) {
      throw FirebaseAuthException(
        code: 'wrong-password',
        message: 'Wrong password',
      );
    }
    return MockUserCredential();
  }

  @override
  Future<UserCredential> register({
    required String name,
    required String email,
    required String password,
  }) async {
    lastName = name;
    lastEmail = email;
    lastPassword = password;
    if (failRegister) {
      throw FirebaseAuthException(
        code: 'email-already-in-use',
        message: 'Already used',
      );
    }
    return MockUserCredential();
  }

  @override
  Future<void> resetPassword(String email) async {
    lastEmail = email;
    if (failReset) {
      throw FirebaseAuthException(code: 'user-not-found', message: 'Not found');
    }
  }
}

class MockUserCredential implements UserCredential {
  @override
  User? get user => MockUser(uid: 'test-user');

  @override
  AdditionalUserInfo? get additionalUserInfo => null;

  @override
  AuthCredential? get credential => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeAuthService auth;

  Future<void> showPage(WidgetTester tester) async {
    auth = FakeAuthService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authServiceProvider.overrideWithValue(auth)],
        child: const MaterialApp(home: AuthPage()),
      ),
    );
  }

  Future<void> enterLogin(
    WidgetTester tester, {
    String email = 'test@example.com',
    String password = 'password123',
  }) async {
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), email);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      password,
    );
  }

  testWidgets('shows login form', (tester) async {
    await showPage(tester);

    expect(find.text('Welcome to HouseDuties!'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
  });

  testWidgets('does not submit invalid login form', (tester) async {
    await showPage(tester);

    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(auth.lastEmail, isNull);
  });

  testWidgets('logs in with trimmed email', (tester) async {
    await showPage(tester);
    await enterLogin(tester, email: ' test@example.com ');

    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(auth.lastEmail, 'test@example.com');
    expect(auth.lastPassword, 'password123');
  });

  testWidgets('shows login errors', (tester) async {
    await showPage(tester);
    auth.failLogin = true;
    await enterLogin(tester);

    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.text('Incorrect email or password.'), findsOneWidget);
  });

  testWidgets('switches to registration form', (tester) async {
    await showPage(tester);

    await tester.tap(find.text("Don't have an account? Register"));
    await tester.pumpAndSettle();

    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Confirm password'), findsOneWidget);
    expect(find.text('Forgot password?'), findsNothing);
  });

  testWidgets('validates registration fields', (tester) async {
    await showPage(tester);

    await tester.tap(find.text("Don't have an account? Register"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your name'), findsOneWidget);
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    expect(find.text('Confirm your password'), findsOneWidget);
  });

  testWidgets('validates password length during registration', (tester) async {
    await showPage(tester);
    await tester.tap(find.text("Don't have an account? Register"));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Name'), 'Anna');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'anna@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      '123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm password'),
      '123',
    );

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Use at least 6 characters'), findsOneWidget);
  });

  testWidgets('validates password confirmation', (tester) async {
    await showPage(tester);
    await tester.tap(find.text("Don't have an account? Register"));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Name'), 'Anna');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'anna@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'password123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm password'),
      'different123',
    );

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('registers with trimmed name and email', (tester) async {
    await showPage(tester);
    await tester.tap(find.text("Don't have an account? Register"));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Name'),
      '  Anna  ',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      ' anna@example.com ',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'password123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm password'),
      'password123',
    );

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(auth.lastName, 'Anna');
    expect(auth.lastEmail, 'anna@example.com');
  });

  testWidgets('shows registration Firebase errors', (tester) async {
    await showPage(tester);
    auth.failRegister = true;
    await tester.tap(find.text("Don't have an account? Register"));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Name'), 'Anna');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'anna@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'password123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm password'),
      'password123',
    );

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(
      find.text('An account already exists with this email.'),
      findsOneWidget,
    );
  });

  testWidgets('toggles password visibility', (tester) async {
    await showPage(tester);

    final passwordField = find.widgetWithText(TextFormField, 'Password');

    var editableText = tester.widget<EditableText>(
      find.descendant(of: passwordField, matching: find.byType(EditableText)),
    );

    expect(editableText.obscureText, isTrue);

    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pumpAndSettle();

    editableText = tester.widget<EditableText>(
      find.descendant(of: passwordField, matching: find.byType(EditableText)),
    );

    expect(editableText.obscureText, isFalse);
  });

  testWidgets('rejects invalid password reset email', (tester) async {
    await showPage(tester);

    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email address first.'), findsOneWidget);
  });

  testWidgets('sends password reset email', (tester) async {
    await showPage(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      ' test@example.com ',
    );

    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    expect(auth.lastEmail, 'test@example.com');
    expect(
      find.text('If an account exists, a password reset email will be sent.'),
      findsOneWidget,
    );
  });

  testWidgets('handles user-not-found reset without revealing account status', (
    tester,
  ) async {
    await showPage(tester);
    auth.failReset = true;
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'test@example.com',
    );

    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    expect(
      find.text('If an account exists, a password reset email will be sent.'),
      findsOneWidget,
    );
  });
}
