import 'package:flutter_test/flutter_test.dart';
import 'package:tbxpert/models/medicine_reminder.dart';
import 'package:tbxpert/utils/reminder_calendar.dart';

void main() {
  test('calendar dots stay gray for pending reminders', () {
    final reminder = MedicineReminder(
      date: DateTime(2026, 5, 24),
      time: '08:00',
      name: 'Paracetamol',
      dose: '1',
      doseUnit: 'Tablet',
      beforeMeal: false,
      afterMeal: true,
    );

    expect(
      reminderCalendarDotColor(reminder),
      reminderCalendarPendingColor.withValues(alpha: 0.7),
    );
  });

  test('calendar dots turn blue for taken reminders', () {
    final reminder = MedicineReminder(
      date: DateTime(2026, 5, 24),
      time: '08:00',
      name: 'Paracetamol',
      dose: '1',
      doseUnit: 'Tablet',
      beforeMeal: false,
      afterMeal: true,
      status: 'done',
      doneAt: '08:35',
    );

    expect(reminderCalendarDotColor(reminder), reminderCalendarDoneColor);
  });
}