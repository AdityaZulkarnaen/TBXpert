import '../models/medicine_reminder.dart';
import 'package:flutter/foundation.dart';

class ReminderStore {
  ReminderStore._();

  static final ReminderStore instance = ReminderStore._();

  final ValueNotifier<List<MedicineReminder>> reminders =
      ValueNotifier<List<MedicineReminder>>([]);

  void replaceAll(List<MedicineReminder> items) {
    reminders.value = List.unmodifiable(items);
  }

  void setReminders(List<MedicineReminder> items) {
    reminders.value = List.unmodifiable(items);
  }

  void addAll(List<MedicineReminder> items) {
    if (items.isEmpty) return;
    reminders.value = List.unmodifiable([...reminders.value, ...items]);
  }

  void upsert(MedicineReminder reminder) {
    final List<MedicineReminder> items = List.of(reminders.value);
    final int index = items.indexWhere((item) => item.id == reminder.id);
    if (index == -1) {
      items.add(reminder);
    } else {
      items[index] = reminder;
    }
    reminders.value = List.unmodifiable(items);
  }
}
