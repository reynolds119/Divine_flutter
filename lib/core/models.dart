class Profile {
  final String userId;
  final String? email;
  final String? fullName;
  final String? phone;
  final String deliveryChannel;
  final String? nationality;
  final String? occupation;
  final String? profilePhoto;
  final String role;
  final String registrationStatus;

  const Profile({
    required this.userId,
    this.email,
    this.fullName,
    this.phone,
    this.deliveryChannel = 'email',
    this.nationality,
    this.occupation,
    this.profilePhoto,
    this.role = 'member',
    this.registrationStatus = 'APPROVED',
  });

  factory Profile.fromMap(Map<String, dynamic> m, {String? fallbackEmail, String? fallbackPhone, String? userId}) {
    String? nonEmpty(dynamic v) => (v is String && v.isNotEmpty) ? v : null;
    return Profile(
      userId: userId ?? m['user_id'] as String,
      email: nonEmpty(m['email']) ?? nonEmpty(fallbackEmail),
      fullName: m['full_name'] as String?,
      phone: nonEmpty(m['phone']) ?? nonEmpty(fallbackPhone),
      deliveryChannel: nonEmpty(m['delivery_channel']) ?? 'email',
      nationality: m['nationality'] as String?,
      occupation: m['occupation'] as String?,
      profilePhoto: m['profile_photo'] as String?,
      role: nonEmpty(m['role']) ?? 'member',
      registrationStatus: nonEmpty(m['registration_status']) ?? 'APPROVED',
    );
  }

  Profile copyWith({String? profilePhoto, String? fullName, String? phone, String? deliveryChannel, String? nationality, String? occupation}) =>
      Profile(
        userId: userId,
        email: email,
        fullName: fullName ?? this.fullName,
        phone: phone ?? this.phone,
        deliveryChannel: deliveryChannel ?? this.deliveryChannel,
        nationality: nationality ?? this.nationality,
        occupation: occupation ?? this.occupation,
        profilePhoto: profilePhoto ?? this.profilePhoto,
        role: role,
        registrationStatus: registrationStatus,
      );

  String get firstName => (fullName ?? '').trim().split(RegExp(r'\s+')).first;
  bool get isAdmin => role == 'admin';
}

/// One scripture delivered to the signed-in member (a row of `deliveries` plus its `scriptures` row).
class Delivery {
  final String id;
  final String scriptureId;
  final DateTime deliveredAt;
  final String? source;
  final String? topic;
  bool saved;
  final String reference;
  final String body;
  final String? note;

  Delivery({
    required this.id,
    required this.scriptureId,
    required this.deliveredAt,
    required this.saved,
    required this.reference,
    required this.body,
    this.source,
    this.topic,
    this.note,
  });

  String get tag => source == 'assigned' && topic != null && topic!.isNotEmpty
      ? '#${topic!.replaceAll(RegExp(r'\s+'), '')} · for you'
      : 'Your passport scripture';
}

class SavedVerse {
  final String id;
  final DateTime? deliveredAt;
  final String reference;
  final String body;
  const SavedVerse({required this.id, required this.deliveredAt, required this.reference, required this.body});
}

class FeedbackItem {
  final String message;
  final DateTime? createdAt;
  const FeedbackItem(this.message, this.createdAt);
}

class BankAccountOption {
  final String id;
  final String currency;
  const BankAccountOption(this.id, this.currency);
}
