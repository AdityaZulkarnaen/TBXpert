import '../models/medicine_reminder.dart';
import 'package:flutter/foundation.dart';

class ReminderStore {
  ReminderStore._();

  static final ReminderStore instance = ReminderStore._();

  final ValueNotifier<List<MedicineReminder>> reminders =
      ValueNotifier<List<MedicineReminder>>([]);

  void setReminders(List<MedicineReminder> items) {
    reminders.value = List.unmodifiable(items);
  }

  void addAll(List<MedicineReminder> items) {
    if (items.isEmpty) return;
    reminders.value = List.unmodifiable([...reminders.value, ...items]);
  }
}
