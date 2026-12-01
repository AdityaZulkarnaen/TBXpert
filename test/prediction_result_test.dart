import 'package:flutter_test/flutter_test.dart';
import 'package:tbxpert/services/api_service.dart';

void main() {
  modelTests();
  test('a positive label below 50 stays positive', () {
    final r = PredictionResult.fromJson(
        {'label': 'TBC', 'confidence': 40, 'probability_tbc': 0.40});
    expect(r.isPositive, isTrue);
    expect(r.tbScore, 40);
  });

  test('any other label is negative', () {
    for (final label in ['Sehat', 'Tidak terindikasi']) {
      final r =
          PredictionResult.fromJson({'label': label, 'probability_tbc': 0.30});
      expect(r.isPositive, isFalse);
      expect(r.tbScore, 30);
    }
  });
}

void modelTests() {
  test('model defaults to audio', () {
    expect(PredictionResult.fromJson({'label': 'TBC'}).model, 'audio');
  });

  test('model is read from the response', () {
    final r = PredictionResult.fromJson({'label': 'TBC', 'model': 'audio+klinis'});
    expect(r.model, 'audio+klinis');
  });
}
