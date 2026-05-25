import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/medicine_reminder.dart';

class ReminderService {
  ReminderService._();

  static final ReminderService instance = ReminderService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _collection(String uid) {
    return _firestore.collection('users').doc(uid).collection('medicineReminders');
  }

  Stream<List<MedicineReminder>> watchReminders(String uid) {
    return _collection(uid)
        .orderBy('date')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => MedicineReminder.fromMap(doc.id, doc.data()))
              .toList()
            ..sort((left, right) {
              final int dateCompare = left.date.compareTo(right.date);
              if (dateCompare != 0) return dateCompare;
              return left.time.compareTo(right.time);
            }),
        );
  }

  Future<List<MedicineReminder>> fetchReminders(String uid) async {
    final snapshot = await _collection(uid).orderBy('date').get();
    return snapshot.docs
        .map((doc) => MedicineReminder.fromMap(doc.id, doc.data()))
        .toList()
      ..sort((left, right) {
        final int dateCompare = left.date.compareTo(right.date);
        if (dateCompare != 0) return dateCompare;
        return left.time.compareTo(right.time);
      });
  }

  Future<List<MedicineReminder>> saveReminders({
    required String uid,
    required List<MedicineReminder> reminders,
  }) async {
    if (reminders.isEmpty) return const [];

    final batch = _firestore.batch();
    final List<MedicineReminder> saved = [];

    for (final reminder in reminders) {
      final doc = reminder.id == null || reminder.id!.isEmpty
          ? _collection(uid).doc()
          : _collection(uid).doc(reminder.id);
      final DateTime dueAt = reminder.dueAt ?? _combineDateTime(reminder.date, reminder.time);
      final MedicineReminder normalized = reminder.copyWith(
        id: doc.id,
        dueAt: dueAt,
        status: reminder.isDone ? 'done' : 'pending',
      );
      batch.set(doc, <String, dynamic>{
        ...normalized.toMap(),
        'uid': uid,
        'emailStatus': normalized.isDone ? 'sent' : 'pending',
        'emailAttemptCount': 0,
        'updatedAt': FieldValue.serverTimestamp(),
        if (normalized.doneAt == null) 'doneAt': FieldValue.delete(),
      }, SetOptions(merge: true));
      saved.add(normalized);
    }

    await batch.commit();
    return saved;
  }

  Future<void> markDone({
    required String uid,
    required String reminderId,
    required String doneAt,
  }) async {
    await _collection(uid).doc(reminderId).set(
      <String, dynamic>{
        'status': 'done',
        'doneAt': doneAt,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> deleteReminder({
    required String uid,
    required String reminderId,
  }) async {
    await _collection(uid).doc(reminderId).delete();
  }

  Future<void> markPending({
    required String uid,
    required String reminderId,
  }) async {
    await _collection(uid).doc(reminderId).set(
      <String, dynamic>{
        'status': 'pending',
        'doneAt': FieldValue.delete(),
        'emailStatus': 'pending',
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  DateTime _combineDateTime(DateTime date, String time) {
    final parts = time.split(':');
    final int hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final int minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return DateTime(date.year, date.month, date.day, hour, minute);
  }
}
