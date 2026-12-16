// LAB 5: unit tests for HouseDuties models.

import 'package:flutter_test/flutter_test.dart';

import 'package:house_duties/models/cleaning_task.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/shopping_item.dart';
import 'package:house_duties/models/reminder_settings.dart';

void main() {
  group('CleaningTask', () {
    test('Task survives a JSON round trip', () {
      const task = CleaningTask(name: 'Clean the kitchen', isCompleted: true);

      final restored = CleaningTask.fromJson(task.toJson());

      expect(restored.name, task.name);
      expect(restored.isCompleted, true);
    });

    test('copyWith updates completion without changing the original', () {
      const task = CleaningTask(name: 'Wash dishes');

      final completed = task.copyWith(isCompleted: true);

      expect(task.isCompleted, false);
      expect(completed.isCompleted, true);
      expect(completed.name, task.name);
    });
  });

  group('CleaningShift', () {
    test('Shift survives a JSON round trip', () {
      const shift = CleaningShift(
        task: 'Clean the sink',
        room: 'Bathroom',
        assignedTo: 'Test user',
        assignedToUid: 'test-uid',
        isCompleted: true,
      );

      final restored = CleaningShift.fromJson(shift.toJson());

      expect(restored.task, shift.task);
      expect(restored.room, shift.room);
      expect(restored.assignedTo, shift.assignedTo);
      expect(restored.assignedToUid, shift.assignedToUid);
      expect(restored.isCompleted, true);
    });
  });

  group('ShoppingItem', () {
    test('Shopping item survives a JSON round trip', () {
      const item = ShoppingItem(name: 'Milk', quantity: 2, isBought: true);

      final restored = ShoppingItem.fromJson(item.toJson());

      expect(restored.name, item.name);
      expect(restored.quantity, 2);
      expect(restored.isBought, true);
    });

    test('Invalid quantities are replaced with a valid default', () {
      expect(ShoppingItem.fromJson({'quantity': 0}).quantity, 1);

      expect(ShoppingItem.fromJson({'quantity': -2}).quantity, 1);

      expect(ShoppingItem.fromJson({'quantity': '3'}).quantity, 3);

      expect(ShoppingItem.fromJson({'quantity': 'invalid'}).quantity, 1);
    });
  });

  group('ReminderSettings', () {
    test('Settings support older JSON and preserve saved values', () {
      final legacy = ReminderSettings.fromJson({'reminder': true});

      expect(legacy.reminder, true);
      expect(legacy.weatherAlerts, true);

      const settings = ReminderSettings(reminder: true, weatherAlerts: false);

      final restored = ReminderSettings.fromJson(settings.toJson());

      expect(restored.reminder, true);
      expect(restored.weatherAlerts, false);
    });
  });
}
