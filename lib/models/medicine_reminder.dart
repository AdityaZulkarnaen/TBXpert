class MedicineReminder {
  final DateTime date;
  final String time;
  final String name;
  final String dose;
  final String doseUnit;
  final bool beforeMeal;
  final bool afterMeal;

  const MedicineReminder({
    required this.date,
    required this.time,
    required this.name,
    required this.dose,
    required this.doseUnit,
    required this.beforeMeal,
    required this.afterMeal,
  });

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
