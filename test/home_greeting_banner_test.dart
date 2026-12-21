import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/screens/home/widgets/home_greeting_banner.dart';

void main() {
  testWidgets('Banner shows the actual greeting, date and active group', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeGreetingBanner(
            name: 'Aurora Perlini',
            groupName: 'Our sweet home',
            now: DateTime(2026, 12, 21, 9),
          ),
        ),
      ),
    );
    expect(find.text('Good morning, Aurora!'), findsOneWidget);
    expect(find.text('Monday, 21 December'), findsOneWidget);
    expect(find.text('Our sweet home'), findsOneWidget);
    expect(find.byType(InkWell), findsNothing);
  });
}
