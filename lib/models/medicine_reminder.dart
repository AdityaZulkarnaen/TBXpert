class MedicineReminder {
  final DateTime date;
  final String time;
  final String name;
  final String dose;
  final String doseUnit;
  final bool beforeMeal;
  final bool afterMeal;
  final String? doneAt;

  const MedicineReminder({
    required this.date,
    required this.time,
    required this.name,
    required this.dose,
    required this.doseUnit,
    required this.beforeMeal,
    required this.afterMeal,
    this.doneAt,
  });

  MedicineReminder copyWith({
    DateTime? date,
    String? time,
    String? name,
    String? dose,
    String? doseUnit,
    bool? beforeMeal,
    bool? afterMeal,
    String? doneAt,
  }) {
    return MedicineReminder(
      date: date ?? this.date,
      time: time ?? this.time,
      name: name ?? this.name,
      dose: dose ?? this.dose,
      doseUnit: doseUnit ?? this.doseUnit,
      beforeMeal: beforeMeal ?? this.beforeMeal,
      afterMeal: afterMeal ?? this.afterMeal,
      doneAt: doneAt ?? this.doneAt,
    );
  }

  String get doseLabel => '$dose $doseUnit';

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
}
