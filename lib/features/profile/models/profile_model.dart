import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:equatable/equatable.dart';

class ProfileModel extends Equatable {
  final String ownerUid;

  final String displayName;

  final String email;

  final bool isEmailVerified;

  final String photoPath;

  final DateTime? memberSince;

  final DateTime createdAt;

  final DateTime updatedAt;

  const ProfileModel({
    required this.ownerUid,
    required this.displayName,
    required this.email,
    required this.isEmailVerified,
    required this.photoPath,
    required this.memberSince,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get hasProfileImage => photoPath.isNotEmpty;

  String get verificationStatus =>
      isEmailVerified ? 'Email Verified' : 'Email Not Verified';

  String get initials {
    final words = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

    if (words.isEmpty) {
      return 'FT';
    }

    if (words.length == 1) {
      return String.fromCharCode(words.first.runes.first).toUpperCase();
    }

    final first = String.fromCharCode(words.first.runes.first);

    final last = String.fromCharCode(words.last.runes.first);

    return '$first$last'.toUpperCase();
  }

  factory ProfileModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document, {
    required User authUser,
  }) {
    final data = document.data();

    if (!document.exists || data == null) {
      throw const FormatException('User profile not found.');
    }

    final ownerUid = data['ownerUid'];

    final displayName = data['displayName'];

    final photoPath = data['photoPath'];

    final createdAt = data['createdAt'];

    final updatedAt = data['updatedAt'];

    if (ownerUid is! String ||
        ownerUid.isEmpty ||
        ownerUid != document.id ||
        ownerUid != authUser.uid) {
      throw const FormatException('Invalid profile owner.');
    }

    if (displayName is! String ||
        displayName.trim().isEmpty ||
        displayName.runes.length > 60) {
      throw const FormatException('Invalid profile display name.');
    }

    if (photoPath is! String || !_isValidPhotoPath(photoPath, ownerUid)) {
      throw const FormatException('Invalid profile image path.');
    }

    if (createdAt is! Timestamp || updatedAt is! Timestamp) {
      throw const FormatException('Invalid profile timestamps.');
    }

    if (updatedAt.toDate().isBefore(createdAt.toDate())) {
      throw const FormatException('Invalid profile update date.');
    }

    return ProfileModel(
      ownerUid: ownerUid,
      displayName: displayName,
      email: authUser.email ?? '',
      isEmailVerified: authUser.emailVerified,
      photoPath: photoPath,
      memberSince: authUser.metadata.creationTime,
      createdAt: createdAt.toDate(),
      updatedAt: updatedAt.toDate(),
    );
  }

  static bool _isValidPhotoPath(String path, String ownerUid) {
    if (path.isEmpty) {
      return true;
    }

    final segments = path.split('/');

    if (segments.length != 2 || segments.first != ownerUid) {
      return false;
    }

    final filePattern = RegExp(r'^[A-Za-z0-9_-]{1,100}\.(jpg|jpeg|png|webp)$');

    return filePattern.hasMatch(segments.last);
  }

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [
    ownerUid,
    displayName,
    email,
    isEmailVerified,
    photoPath,
    memberSince,
    createdAt,
    updatedAt,
  ];
}
