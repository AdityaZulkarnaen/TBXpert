import 'package:flutter_test/flutter_test.dart';
import 'package:tbxpert/services/api_service.dart';

void main() {
  group('ApiService.parseResponse', () {
    test('200 with error throws ApiException carrying the exact message', () {
      const m = 'Suara batuk tidak terdeteksi. Rekam ulang.';
      expect(
        () => ApiService.parseResponse(200, '{"error":"$m"}'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', m)),
      );
    });
    test('200 success parses', () {
      final r = ApiService.parseResponse(
          200, '{"label":"TBC","probability_tbc":0.6,"model":"audio+klinis"}');
      expect(r.isPositive, isTrue);
      expect(r.tbScore, 60);
      expect(r.model, 'audio+klinis');
    });
    test('200 without model gives audio', () {
      expect(ApiService.parseResponse(200, '{"label":"Sehat"}').model, 'audio');
    });
    test('500 throws ApiException', () {
      expect(() => ApiService.parseResponse(500, 'oops'),
          throwsA(isA<ApiException>()));
    });
    test('non-200 with server error body keeps its message', () {
      expect(
        () => ApiService.parseResponse(413, '{"error":"File terlalu besar."}'),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', 'File terlalu besar.')),
      );
    });
  });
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
