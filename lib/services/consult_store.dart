import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/chat_message.dart';

/// Per-user persistence for the Consult AI chat, stored under
/// `users/{uid}/consultMessages`. History stays until the user clears it.
class ConsultStore {
  ConsultStore._();

  static final ConsultStore instance = ConsultStore._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Messages collection for the signed-in user, or null when signed out.
  CollectionReference<Map<String, dynamic>>? _messages() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('consultMessages');
  }

  /// Live, chronologically ordered chat history for the current user.
  Stream<List<ChatMessage>> watch() {
    final col = _messages();
    if (col == null) return Stream.value(const <ChatMessage>[]);
    return col.orderBy('createdAt').snapshots().map((snap) {
      return snap.docs.map((doc) {
        final data = doc.data();
        final ts = data['createdAt'] as Timestamp?;
        return ChatMessage(
          id: doc.id,
          text: data['text'] as String? ?? '',
          fromUser: data['fromUser'] as bool? ?? false,
          // Null briefly while the server timestamp resolves on a local write.
          createdAt: ts?.toDate() ?? DateTime.now(),
        );
      }).toList();
    });
  }

  /// Appends a message; the server timestamp drives chronological ordering.
  Future<void> add({required String text, required bool fromUser}) async {
    final col = _messages();
    if (col == null) return;
    await col.add({
      'text': text,
      'fromUser': fromUser,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Deletes the whole conversation (the "clear chat" action).
  Future<void> clear() async {
    final col = _messages();
    if (col == null) return;
    final snap = await col.get();
    await _deleteAll(snap.docs);
  }

  Future<void> _deleteAll(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    if (docs.isEmpty) return;
    final batch = _firestore.batch();
    for (final doc in docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}
