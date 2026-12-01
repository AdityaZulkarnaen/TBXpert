/// Optional symptom answers sent with the cough recording. Keys and ranges
/// mirror the server's `clinical` field.
class ClinicalAnswers {
  final int age;
  final String sex; // 'male' | 'female'
  final double heightCm;
  final double weightKg;
  final int coughDays;
  final bool tbPrior,
      hemoptysis,
      weightLoss,
      smokedLastWeek,
      fever,
      nightSweats;

  const ClinicalAnswers({
    required this.age,
    required this.sex,
    required this.heightCm,
    required this.weightKg,
    required this.coughDays,
    required this.tbPrior,
    required this.hemoptysis,
    required this.weightLoss,
    required this.smokedLastWeek,
    required this.fever,
    required this.nightSweats,
  });

  static String _yn(bool v) => v ? 'yes' : 'no';

  Map<String, Object> toJson() => {
        'age': age,
        'sex': sex,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'cough_days': coughDays,
        'tb_prior': _yn(tbPrior),
        'hemoptysis': _yn(hemoptysis),
        'weight_loss': _yn(weightLoss),
        'smoked_last_week': _yn(smokedLastWeek),
        'fever': _yn(fever),
        'night_sweats': _yn(nightSweats),
      };

  /// Returns an English message naming the first bad field, or null if valid.
  String? validate() {
    if (age < 18 || age > 100) return 'Age must be between 18 and 100.';
    if (sex != 'male' && sex != 'female') return 'Please select your sex.';
    if (!(heightCm >= 100 && heightCm <= 230)) {
      return 'Height must be between 100 and 230 cm.';
    }
    if (!(weightKg >= 25 && weightKg <= 250)) {
      return 'Weight must be between 25 and 250 kg.';
    }
    if (coughDays < 1 || coughDays > 365) {
      return 'Cough duration must be between 1 and 365 days.';
    }
    return null;
  }
}
