import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import '../models/chat_message.dart';

/// Raised for recoverable Gemini failures so the chat UI can surface a
/// friendly message instead of a raw exception.
class GeminiException implements Exception {
  final String message;
  GeminiException(this.message);

  @override
  String toString() => message;
}

/// Thin wrapper over the Gemini REST API (Generative Language API).
///
/// The API key lives in a gitignored `.env` file at the project root
/// (loaded in `main()`); copy `.env.example` to `.env` and set GEMINI_API_KEY.
class GeminiService {
  GeminiService();

  /// Read from the `.env` file via flutter_dotenv. Empty when unset/missing.
  String get _apiKey => dotenv.maybeGet('GEMINI_API_KEY') ?? '';

  /// Model id, overridable via GEMINI_MODEL in `.env` so different free-tier
  /// models can be tried without touching code.
  String get _model {
    final m = dotenv.maybeGet('GEMINI_MODEL')?.trim();
    return (m == null || m.isEmpty) ? 'gemini-2.5-flash' : m;
  }

  /// Steers the assistant towards a focused, safe TB-screening explainer.
  static const String _systemPrompt =
      'You are TBXpert AI, a health assistant in a cough-based tuberculosis (TB) '
      'screening app. Your task is to explain screening results, TB symptoms, '
      'prevention, and next steps in friendly, concise, easy-to-understand English. '
      'Always remind users that the app provides an initial screening only, not a '
      'medical diagnosis, and recommend consulting a doctor or health facility '
      'for definitive tests (e.g., sputum test or chest X-ray). Do not provide '
      'specific medication dosages. If questions are outside TB/health topics, '
      'politely steer the user back.';

  /// True when an API key was supplied at build time.
  bool get isConfigured => _apiKey.isNotEmpty;

  /// Sends the conversation [history] (oldest first, ending with the latest
  /// user message) to Gemini and returns the assistant's reply text.
  ///
  /// [history] must start with a user-role message — Gemini rejects a leading
  /// model turn — so do not include UI-only greetings.
  Future<String> generateReply(List<ChatMessage> history) async {
    if (!isConfigured) {
      throw GeminiException(
        'Gemini API key is not set. Add GEMINI_API_KEY to the .env file.',
      );
    }

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/'
      '$_model:generateContent?key=$_apiKey',
    );

    final contents = [
      for (final m in history)
        {
          'role': m.fromUser ? 'user' : 'model',
          'parts': [
            {'text': m.text}
          ],
        }
    ];

    final body = jsonEncode({
      'system_instruction': {
        'parts': [
          {'text': _systemPrompt}
        ],
      },
      'contents': contents,
      'generationConfig': {
        'temperature': 0.7,
        'maxOutputTokens': 1024,
      },
    });

    // Free-tier quota throttling (429) is common; retry a couple of times
    // when the server's suggested delay is short before giving up.
    const maxAttempts = 3;
    for (var attempt = 1;; attempt++) {
      http.Response res;
      try {
        res = await http.post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: body,
        );
      } catch (_) {
        throw GeminiException(
          'Unable to reach the AI service. Check your internet connection.',
        );
      }

      if (res.statusCode == 200) return _parseReply(res);

      if (res.statusCode == 429) {
        final retry = _retryDelaySeconds(res.body);
        // Only auto-retry transient throttling that suggests a short wait.
        if (attempt < maxAttempts && retry > 0 && retry <= 15) {
          await Future.delayed(Duration(seconds: retry));
          continue;
        }
        throw GeminiException(
          'AI rate limit (429) reached'
          '${retry > 0 ? ', wait ~$retry seconds' : ''}. '
          'Details: ${_apiMessage(res.body)}',
        );
      }

      throw GeminiException(_errorMessage(res));
    }
  }

  String _parseReply(http.Response res) {
    final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final candidates = json['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw GeminiException('The AI did not return a response. Please try again.');
    }
    final parts =
        ((candidates.first as Map)['content'] as Map?)?['parts'] as List?;
    final text = (parts ?? const [])
        .map((p) => (p as Map)['text'] ?? '')
        .join()
        .toString()
        .trim();
    return text.isEmpty ? "Sorry, I don't have an answer for that yet." : text;
  }

  /// Seconds from the 429 body's RetryInfo (e.g. "21s"), or 0 if absent.
  int _retryDelaySeconds(String body) {
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      final details = (json['error'] as Map?)?['details'] as List?;
      for (final d in details ?? const []) {
        final delay = (d as Map)['retryDelay'];
        if (delay is String && delay.endsWith('s')) {
          final secs = double.tryParse(delay.substring(0, delay.length - 1));
          if (secs != null) return secs.ceil();
        }
      }
    } catch (_) {
      // Fall through to the default.
    }
    return 0;
  }

  /// Surfaces the API's own error message when present, else a generic note.
  String _errorMessage(http.Response res) {
    final msg = _apiMessage(res.body);
    if (msg.isNotEmpty) return 'AI error (${res.statusCode}): $msg';
    return 'The AI service is having issues (code ${res.statusCode}). '
      'Please try again shortly.';
  }

  /// Extracts `error.message` from a JSON error body, or '' if unavailable.
  String _apiMessage(String body) {
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      final msg = (json['error'] as Map?)?['message'];
      if (msg is String) return msg;
    } catch (_) {
      // Fall through.
    }
    return '';
  }
}
