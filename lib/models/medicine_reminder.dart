import 'package:cloud_firestore/cloud_firestore.dart';

class MedicineReminder {
  final String? id;
  final DateTime date;
  final String time;
  final DateTime? dueAt;
  final String name;
  final String dose;
  final String doseUnit;
  final bool beforeMeal;
  final bool afterMeal;
  final int timesPerDay;
  final String status;
  final String? doneAt;

  const MedicineReminder({
    this.id,
    required this.date,
    required this.time,
    this.dueAt,
    required this.name,
    required this.dose,
    required this.doseUnit,
    required this.beforeMeal,
    required this.afterMeal,
    this.timesPerDay = 1,
    this.status = 'pending',
    this.doneAt,
  });

  MedicineReminder copyWith({
    String? id,
    DateTime? date,
    String? time,
    DateTime? dueAt,
    String? name,
    String? dose,
    String? doseUnit,
    bool? beforeMeal,
    bool? afterMeal,
    int? timesPerDay,
    String? status,
    String? doneAt,
  }) {
    return MedicineReminder(
      id: id ?? this.id,
      date: date ?? this.date,
      time: time ?? this.time,
      dueAt: dueAt ?? this.dueAt,
      name: name ?? this.name,
      dose: dose ?? this.dose,
      doseUnit: doseUnit ?? this.doseUnit,
      beforeMeal: beforeMeal ?? this.beforeMeal,
      afterMeal: afterMeal ?? this.afterMeal,
      timesPerDay: timesPerDay ?? this.timesPerDay,
      status: status ?? this.status,
      doneAt: doneAt ?? this.doneAt,
    );
  }

  factory MedicineReminder.fromMap(String id, Map<String, dynamic> data) {
    return MedicineReminder(
      id: id,
      date: _toDate(data['date']),
      time: data['time'] as String? ?? '00:00',
      dueAt: _toDateTime(data['dueAt']),
      name: data['name'] as String? ?? '',
      dose: data['dose'] as String? ?? '1',
      doseUnit: data['doseUnit'] as String? ?? 'Tablet',
      beforeMeal: data['beforeMeal'] as bool? ?? false,
      afterMeal: data['afterMeal'] as bool? ?? false,
      timesPerDay: data['timesPerDay'] as int? ?? 1,
      status: data['status'] as String? ?? 'pending',
      doneAt: data['doneAt'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'date': Timestamp.fromDate(DateTime(date.year, date.month, date.day)),
      'time': time,
      if (dueAt != null) 'dueAt': Timestamp.fromDate(dueAt!),
      'name': name,
      'dose': dose,
      'doseUnit': doseUnit,
      'beforeMeal': beforeMeal,
      'afterMeal': afterMeal,
      'timesPerDay': timesPerDay,
      'status': status,
      if (doneAt != null) 'doneAt': doneAt,
    };
  }

  String get doseLabel => '$dose $doseUnit';

  bool get isDone => status == 'done' || doneAt != null;

  String get consumeLabel {
    if (beforeMeal && afterMeal) {
      return 'Before or After meal';
    }
    if (beforeMeal) {
      return 'Before meal';
    }
    if (afterMeal) {
      return 'After meal';
    }
    return 'Anytime';
  }

  static DateTime _toDate(dynamic value) {
    if (value is Timestamp) {
      return DateTime(
          value.toDate().year, value.toDate().month, value.toDate().day);
    }
    if (value is DateTime) {
      return DateTime(value.year, value.month, value.day);
    }
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.now();
    }
    return DateTime.now();
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
