import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  final String uid;
  final String name;
  final String email;
  final String provider;
  final String? picEmail;
  final String? picName;
  final String? picRelation;
  final String? picStartTime;
  final String? picEndTime;
  final int? medicationStreak;
  final DateTime? medicationStreakUpdatedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    required this.provider,
    this.picEmail,
    this.picName,
    this.picRelation,
    this.picStartTime,
    this.picEndTime,
    this.medicationStreak,
    this.medicationStreakUpdatedAt,
    this.createdAt,
    this.updatedAt,
  });

  /// A Person In Contact is linked once we have at least their email.
  bool get hasPic => (picEmail ?? '').trim().isNotEmpty;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> data) {
    return UserProfile(
      uid: uid,
      name: data['name'] as String? ?? '',
      email: data['email'] as String? ?? '',
      provider: data['provider'] as String? ?? 'email',
      picEmail: data['picEmail'] as String?,
      picName: data['picName'] as String?,
      picRelation: data['picRelation'] as String?,
      picStartTime: data['picStartTime'] as String?,
      picEndTime: data['picEndTime'] as String?,
      medicationStreak: data['medicationStreak'] as int?,
      medicationStreakUpdatedAt: _toDateTime(data['medicationStreakUpdatedAt']),
      createdAt: _toDateTime(data['createdAt']),
      updatedAt: _toDateTime(data['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'name': name,
      'email': email,
      'provider': provider,
      if (picEmail != null) 'picEmail': picEmail,
      if (picName != null) 'picName': picName,
      if (picRelation != null) 'picRelation': picRelation,
      if (picStartTime != null) 'picStartTime': picStartTime,
      if (picEndTime != null) 'picEndTime': picEndTime,
      if (medicationStreak != null) 'medicationStreak': medicationStreak,
      if (medicationStreakUpdatedAt != null)
        'medicationStreakUpdatedAt': medicationStreakUpdatedAt,
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  UserProfile copyWith({
    String? name,
    String? email,
    String? provider,
    String? picEmail,
    String? picName,
    String? picRelation,
    String? picStartTime,
    String? picEndTime,
    int? medicationStreak,
    DateTime? medicationStreakUpdatedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      uid: uid,
      name: name ?? this.name,
      email: email ?? this.email,
      provider: provider ?? this.provider,
      picEmail: picEmail ?? this.picEmail,
      picName: picName ?? this.picName,
      picRelation: picRelation ?? this.picRelation,
      picStartTime: picStartTime ?? this.picStartTime,
      picEndTime: picEndTime ?? this.picEndTime,
      medicationStreak: medicationStreak ?? this.medicationStreak,
      medicationStreakUpdatedAt:
          medicationStreakUpdatedAt ?? this.medicationStreakUpdatedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
