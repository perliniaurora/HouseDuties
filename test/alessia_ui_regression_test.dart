import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/app/app_theme.dart';
import 'package:house_duties/screens/shopping/widgets/shopping_pending_list.dart';

void main() {
  test('AppBar titles remain centered and non-bold in both themes', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      expect(theme.appBarTheme.centerTitle, isTrue);
      expect(theme.appBarTheme.titleTextStyle?.fontWeight, FontWeight.w400);
      expect(theme.appBarTheme.titleTextStyle?.fontSize, 22);
    }
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Add product stays below the count and left aligned in $mode', (
      tester,
    ) async {
      var added = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: mode,
          home: Scaffold(
            body: ShoppingPendingList(
              items: const [],
              busy: false,
              onAdd: () => added = true,
              onBuy: (_) {},
              onEdit: (_) {},
              onDelete: (_) {},
            ),
          ),
        ),
      );
      final count = find.text('0 products to buy');
      final buttonFinder = find.ancestor(
        of: find.text('Add product'),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton),
      );
      expect(count, findsOneWidget);
      expect(buttonFinder, findsOneWidget);
      expect(
        tester.getTopLeft(buttonFinder).dy,
        greaterThan(tester.getBottomLeft(count).dy),
      );
      expect(
        tester.getTopLeft(buttonFinder).dx,
        closeTo(tester.getTopLeft(count).dx, 1),
      );
      final button = tester.widget<FilledButton>(buttonFinder);
      final shape = button.style!.shape!.resolve({}) as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(14));
      final theme = mode == ThemeMode.dark ? AppTheme.dark : AppTheme.light;
      expect(
        button.style!.backgroundColor!.resolve({}),
        theme.colorScheme.primary,
      );
      expect(
        button.style!.foregroundColor!.resolve({}),
        theme.colorScheme.onPrimary,
      );
      await tester.tap(buttonFinder);
      expect(added, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
