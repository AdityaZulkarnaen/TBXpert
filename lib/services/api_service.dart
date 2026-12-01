import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import '../models/clinical_answers.dart';

/// Parsed response from the cough-prediction backend.
class PredictionResult {
  final String status;
  final String prediction;

  /// TB score in 0-100 range (0 = no TB, 100 = TB indicated).
  final double tbScore;

  /// 'audio' or 'audio+klinis' (audio plus symptom answers).
  final String model;

  const PredictionResult({
    required this.status,
    required this.prediction,
    required this.tbScore,
    this.model = 'audio',
  });

  /// Follows the server's label: its threshold (about 36/100) is chosen for
  /// sensitivity, so a 50/100 cut-off here would hide positive screenings.
  bool get isPositive => prediction == 'TB_POSITIVE';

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
        model: (json['model'] as String?) ?? 'audio',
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
      model: (json['model'] as String?) ?? 'audio',
    );
  }
}

/// An error the server reported (or a non-200 status). [message] is shown
/// to the user verbatim.
class ApiException implements Exception {
  final String message;
  const ApiException(this.message);

  @override
  String toString() => message;
}

/// Wraps the prediction backend. Override the endpoint with TBC_API_URL in .env.
class ApiService {
  static const String _defaultEndpoint =
      'https://dimmmaas-tbc-ai.hf.space/predict';

  // A sleeping Space needs time to load the model.
  static const Duration _timeout = Duration(minutes: 3);
  static String get _rawEndpoint {
    final raw = dotenv.env['TBC_API_URL'];
    if (raw == null || raw.trim().isEmpty) {
      return _defaultEndpoint;
    }
    return raw;
  }

  String get _endpoint => _normalizeEndpoint(_rawEndpoint);

  String _normalizeEndpoint(String raw) {
    var url = raw.trim();
    if (url.isEmpty) return _defaultEndpoint;

    final hfPrefix = 'https://huggingface.co/spaces/';
    if (url.startsWith(hfPrefix)) {
      final rest = url.substring(hfPrefix.length);
      final parts = rest.split('/');
      if (parts.length >= 2) {
        final user = _hfSlug(parts[0]);
        final space = _hfSlug(parts[1]);
        url = 'https://$user-$space.hf.space';
      }
    }

    if (!url.endsWith('/predict')) {
      url = url.endsWith('/') ? '${url}predict' : '$url/predict';
    }
    return url;
  }

  String _hfSlug(String value) {
    return value.toLowerCase().replaceAll(RegExp(r'[_.]'), '-');
  }

  /// Uploads the recorded cough audio at [filePath] and returns the model's
  /// prediction from the FastAPI backend.
  Future<PredictionResult> uploadCoughAudio(
    String filePath, {
    ClinicalAnswers? clinical,
  }) async {
    final request = http.MultipartRequest('POST', Uri.parse(_endpoint))
      ..files.add(await http.MultipartFile.fromPath('file', filePath));
    if (clinical != null) {
      request.fields['clinical'] = jsonEncode(clinical.toJson());
    }
    http.Response response;
    try {
      response = await request
          .send()
          .then(http.Response.fromStream)
          .timeout(_timeout);
    } catch (_) {
      throw Exception(
        'Unable to reach the analysis server. Check your connection.',
      );
    }

    return parseResponse(
        response.statusCode, utf8.decode(response.bodyBytes));
  }

  /// Turns a status and body into a result, or an [ApiException] carrying
  /// the server's `error` message (or a generic one when there is none).
  static PredictionResult parseResponse(int status, String body) {
    Map<String, dynamic>? json;
    try {
      final d = jsonDecode(body);
      if (d is Map<String, dynamic>) json = d;
    } catch (_) {}
    final error = json?['error'];
    if (error != null && error.toString().isNotEmpty) {
      throw ApiException(error.toString());
    }
    if (status != 200 || json == null) {
      throw ApiException('Prediction request failed: HTTP $status');
    }
    return PredictionResult.fromJson(json);
  }
}
