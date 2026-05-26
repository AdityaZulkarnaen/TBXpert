import 'dart:convert';

import 'package:http/http.dart' as http;

/// Parsed response from the cough-prediction backend.
class PredictionResult {
  final String status;
  final String prediction;

  /// TB score in 0-100 range (0 = tidak TB, 100 = indikasi TB).
  final double tbScore;

  const PredictionResult({
    required this.status,
    required this.prediction,
    required this.tbScore,
  });

  /// True if the model flagged the sample as TB-positive.
  bool get isPositive => tbScore >= 50;

  static double _toPercent(num value) {
    final v = value.toDouble();
    if (v <= 1) return (v * 100).clamp(0.0, 100.0);
    return v.clamp(0.0, 100.0);
  }

  static double _scoreFromConfidence({
    required bool positive,
    required num confidence,
  }) {
    final confPct = _toPercent(confidence);
    return positive ? confPct : (100 - confPct);
  }

  factory PredictionResult.fromJson(Map<String, dynamic> json) {
    if (json.containsKey('label')) {
      final label = (json['label'] ?? '').toString().toUpperCase();
      final bool positive = label == 'TBC' || label == 'TB_POSITIVE';

      double tbScore = 0.0;
      final confValue = json['confidence'] as num?;
      final probValue = json['probability_tbc'] as num?;
      if (probValue != null) {
        tbScore = _toPercent(probValue);
      } else if (confValue != null) {
        tbScore =
            _scoreFromConfidence(positive: positive, confidence: confValue);
      } else {
        tbScore = positive ? 100.0 : 0.0;
      }

      return PredictionResult(
        status: 'success',
        prediction: positive ? 'TB_POSITIVE' : 'TB_NEGATIVE',
        tbScore: tbScore,
      );
    }

    final rawPrediction = (json['prediction'] as String?) ?? 'TB_NEGATIVE';
    final normalized = rawPrediction.toUpperCase();
    final bool positive = normalized == 'TB_POSITIVE' || normalized == 'TBC';
    double tbScore = 0.0;
    final confValue = json['confidence'] as num?;
    if (confValue != null) {
      tbScore = _scoreFromConfidence(positive: positive, confidence: confValue);
    }

    return PredictionResult(
      status: (json['status'] as String?) ?? 'success',
      prediction: positive ? 'TB_POSITIVE' : 'TB_NEGATIVE',
      tbScore: tbScore,
    );
  }
}

/// Wraps the prediction backend. Currently returns a mocked response so the
/// UI flow can be exercised end-to-end without a live server.
class ApiService {
  static const String _defaultEndpoint = 'http://10.0.2.2:7860/predict';
  static const String _rawEndpoint = String.fromEnvironment(
    'TBC_API_URL',
    defaultValue: _defaultEndpoint,
  );
  String get _endpoint => _normalizeEndpoint(_rawEndpoint);

  String _normalizeEndpoint(String raw) {
    var url = raw.trim();
    if (url.isEmpty) return _defaultEndpoint;

    final hfPrefix = 'https://huggingface.co/spaces/';
    if (url.startsWith(hfPrefix)) {
      final rest = url.substring(hfPrefix.length);
      final parts = rest.split('/');
      if (parts.length >= 2) {
        final user = parts[0];
        final space = parts[1];
        url = 'https://$user-$space.hf.space';
      }
    }

    if (!url.endsWith('/predict')) {
      url = url.endsWith('/') ? '${url}predict' : '$url/predict';
    }
    return url;
  }

  /// Uploads the recorded cough audio at [filePath] and returns the model's
  /// prediction from the FastAPI backend.
  Future<PredictionResult> uploadCoughAudio(String filePath) async {
    final request = http.MultipartRequest('POST', Uri.parse(_endpoint))
      ..files.add(await http.MultipartFile.fromPath('file', filePath));
    http.StreamedResponse streamed;
    try {
      streamed = await request.send();
    } catch (_) {
      throw Exception(
        'Tidak dapat terhubung ke server analisis. Periksa koneksi Anda.',
      );
    }

    final response = await http.Response.fromStream(streamed);
    if (response.statusCode != 200) {
      throw Exception(
        'Prediction request failed: HTTP ${response.statusCode}',
      );
    }

    final json =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final error = json['error'];
    if (error != null && error.toString().isNotEmpty) {
      throw Exception(error.toString());
    }
    return PredictionResult.fromJson(json);
  }
}
