/// A single bubble in the Consult AI chat. Persisted per-user in Firestore
/// (see [ConsultStore]); [createdAt] drives the 7-day retention purge.
class ChatMessage {
  /// Firestore document id. Empty for UI-only / not-yet-persisted messages
  /// (e.g. the welcome greeting).
  final String id;
  final String text;
  final bool fromUser;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.text,
    required this.fromUser,
    required this.createdAt,
  });

  /// Convenience for an in-memory message that isn't backed by a document.
  ChatMessage.local({
    required this.text,
    required this.fromUser,
    DateTime? createdAt,
  })  : id = '',
        createdAt = createdAt ?? DateTime.now();
}
