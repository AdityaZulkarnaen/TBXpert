import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tbxpert/models/medicine_reminder.dart';

void main() {
  test('MedicineReminder serializes and deserializes status fields', () {
    final reminder = MedicineReminder(
      id: 'reminder-1',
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

    final map = reminder.toMap();
    expect(map['status'], 'done');
    expect(map['doneAt'], '08:35');
    expect(map['date'], isA<Timestamp>());

    final roundTripped = MedicineReminder.fromMap('reminder-1', map);
    expect(roundTripped.id, 'reminder-1');
    expect(roundTripped.status, 'done');
    expect(roundTripped.doneAt, '08:35');
    expect(roundTripped.isDone, isTrue);
  });

  test('MedicineReminder defaults to pending when not done', () {
    final reminder = MedicineReminder(
      date: DateTime(2026, 5, 24),
      time: '10:00',
      name: 'Vitamin',
      dose: '1',
      doseUnit: 'Tablet',
      beforeMeal: true,
      afterMeal: false,
    );

    expect(reminder.status, 'pending');
    expect(reminder.isDone, isFalse);
  });
}
