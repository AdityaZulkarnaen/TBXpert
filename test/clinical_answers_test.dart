import 'package:flutter_test/flutter_test.dart';
import 'package:tbxpert/models/clinical_answers.dart';

ClinicalAnswers valid({int age = 45}) => ClinicalAnswers(
      age: age,
      sex: 'male',
      heightCm: 170.5,
      weightKg: 62,
      coughDays: 21,
      tbPrior: false,
      hemoptysis: true,
      weightLoss: true,
      smokedLastWeek: false,
      fever: true,
      nightSweats: false,
    );

void main() {
  test('toJson matches the server contract exactly', () {
    expect(valid().toJson(), {
      'age': 45,
      'sex': 'male',
      'height_cm': 170.5,
      'weight_kg': 62.0,
      'cough_days': 21,
      'tb_prior': 'no',
      'hemoptysis': 'yes',
      'weight_loss': 'yes',
      'smoked_last_week': 'no',
      'fever': 'yes',
      'night_sweats': 'no',
    });
  });

  test('valid answers pass validation', () {
    expect(valid().validate(), isNull);
  });

  test('age 17 is rejected, naming the field', () {
    expect(valid(age: 17).validate(), contains('Age'));
  });

  test('out-of-range values are rejected', () {
    ClinicalAnswers with_({double h = 170, double w = 60, int d = 21}) =>
        ClinicalAnswers(
          age: 30, sex: 'female', heightCm: h, weightKg: w, coughDays: d,
          tbPrior: false, hemoptysis: false, weightLoss: false,
          smokedLastWeek: false, fever: false, nightSweats: false,
        );
    expect(with_(h: 99).validate(), contains('Height'));
    expect(with_(w: 251).validate(), contains('Weight'));
    expect(with_(d: 0).validate(), contains('Cough'));
    expect(with_(d: 366).validate(), contains('Cough'));
  });
}
