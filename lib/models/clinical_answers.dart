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
    // Same 12-50 range as the server.
    final bmi = weightKg / ((heightCm / 100) * (heightCm / 100));
    if (bmi < 12 || bmi > 50) {
      return 'Please check your height and weight (BMI must be between 12 and 50).';
    }
    return null;
  }

  /// Builds answers from raw form input. Returns exactly one of answers/error;
  /// the error is a specific English message for the first invalid field.
  static ({ClinicalAnswers? answers, String? error}) fromForm({
    required String age,
    required String? sex,
    required String height,
    required String weight,
    required String coughDays,
    bool tbPrior = false,
    bool hemoptysis = false,
    bool weightLoss = false,
    bool smokedLastWeek = false,
    bool fever = false,
    bool nightSweats = false,
  }) {
    double? dec(String t) => double.tryParse(t.trim().replaceAll(',', '.'));
    final a = int.tryParse(age.trim());
    final d = int.tryParse(coughDays.trim());
    final h = dec(height);
    final w = dec(weight);
    // Messages here cover unparseable input; validate() covers the ranges.
    if (a == null)
      return (
        answers: null,
        error: 'Age must be a whole number between 18 and 100.'
      );
    if (sex != 'male' && sex != 'female')
      return (answers: null, error: 'Please select your sex.');
    if (h == null)
      return (answers: null, error: 'Enter your height in cm (100-230).');
    if (w == null)
      return (answers: null, error: 'Enter your weight in kg (25-250).');
    if (d == null)
      return (
        answers: null,
        error:
            'Cough duration must be a whole number of days between 1 and 365.'
      );
    final c = ClinicalAnswers(
      age: a,
      sex: sex!,
      heightCm: h,
      weightKg: w,
      coughDays: d,
      tbPrior: tbPrior,
      hemoptysis: hemoptysis,
      weightLoss: weightLoss,
      smokedLastWeek: smokedLastWeek,
      fever: fever,
      nightSweats: nightSweats,
    );
    final e = c.validate();
    return (answers: e == null ? c : null, error: e);
  }
}
