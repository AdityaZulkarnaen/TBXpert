import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_profile.dart';

class UserProfileService {
  UserProfileService._();

  static final UserProfileService instance = UserProfileService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _firestore.collection('users');

  Future<void> createInitialProfile({
    required User user,
    required String name,
    required String provider,
  }) async {
    final profile = UserProfile(
      uid: user.uid,
      name: name.trim().isEmpty ? user.displayName ?? '' : name.trim(),
      email: user.email ?? '',
      provider: provider,
    );

    await _usersCollection.doc(user.uid).set(profile.toMap());
  }

  Future<void> updatePicEmail({
    required String uid,
    required String picEmail,
  }) async {
    await _usersCollection.doc(uid).set(
      <String, dynamic>{
        'picEmail': picEmail.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// Stores the full Person In Contact details on the user's profile.
  Future<void> updatePic({
    required String uid,
    required String picName,
    required String picEmail,
    required String picRelation,
    required String picStartTime,
    required String picEndTime,
  }) async {
    await _usersCollection.doc(uid).set(
      <String, dynamic>{
        'picName': picName.trim(),
        'picEmail': picEmail.trim(),
        'picRelation': picRelation.trim(),
        'picStartTime': picStartTime.trim(),
        'picEndTime': picEndTime.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> updateMedicationStreak({
    required String uid,
    required int streak,
  }) async {
    await _usersCollection.doc(uid).set(
      <String, dynamic>{
        'medicationStreak': streak,
        'medicationStreakUpdatedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// Removes the linked Person In Contact from the user's profile.
  Future<void> clearPic(String uid) async {
    await _usersCollection.doc(uid).set(
      <String, dynamic>{
        'picName': FieldValue.delete(),
        'picEmail': FieldValue.delete(),
        'picRelation': FieldValue.delete(),
        'picStartTime': FieldValue.delete(),
        'picEndTime': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<UserProfile?> fetchProfile(String uid) async {
    final snapshot = await _usersCollection.doc(uid).get();
    final data = snapshot.data();
    if (data == null) return null;
    return UserProfile.fromMap(snapshot.id, data);
  }

  Stream<UserProfile?> watchProfile(String uid) {
    return _usersCollection.doc(uid).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (data == null) return null;
      return UserProfile.fromMap(snapshot.id, data);
    });
  }

  Future<void> upsertProfile({
    required String uid,
    required String name,
    required String email,
    required String provider,
  }) async {
    final existing = await fetchProfile(uid);
    final profile = (existing ??
            UserProfile(
              uid: uid,
              name: name,
              email: email,
              provider: provider,
            ))
        .copyWith(
      name: name,
      email: email,
      provider: provider,
      updatedAt: DateTime.now(),
    );

    await _usersCollection
        .doc(uid)
        .set(profile.toMap(), SetOptions(merge: true));
  }
}
