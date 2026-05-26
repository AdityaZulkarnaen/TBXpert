import 'dart:async';

/// Simple in-memory bridge to trigger Consult AI requests from other tabs.
class ConsultRequest {
  ConsultRequest._();

  static final ConsultRequest instance = ConsultRequest._();

  final StreamController<String> _controller =
      StreamController<String>.broadcast();

  Stream<String> get stream => _controller.stream;

  void submit(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _controller.add(trimmed);
  }
}
