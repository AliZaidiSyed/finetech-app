import 'package:finetech_app/core/constants/firestore_collections.dart';

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/profile_model.dart';
import '../services/profile_photo_service.dart';

class ProfileException implements Exception {
  final String message;

  const ProfileException(this.message);

  @override
  String toString() => message;
}

class ProfileRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final ProfilePhotoService _photoService;

  ProfileRepository(this._firestore, this._auth, this._photoService);

  String? get currentUserId => _auth.currentUser?.uid;

  Stream<String?> get authUserIds =>
      _auth.authStateChanges().map((user) => user?.uid).distinct();

  User _requireUser(String userId) {
    final user = _auth.currentUser;

    if (user == null || userId.isEmpty || user.uid != userId) {
      throw const ProfileException('Please login again.');
    }

    return user;
  }

  DocumentReference<Map<String, dynamic>> _profileRef(String userId) {
    _requireUser(userId);

    return _firestore.collection(FirestoreCollections.userProfiles).doc(userId);
  }

  String _getDefaultDisplayName(User user) {
    String name = user.displayName ?? '';

    if (name.trim().isEmpty) {
      name = (user.email ?? '').split('@').first;
    }

    name = name
        .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (name.runes.length > 60) {
      name = String.fromCharCodes(name.runes.take(60)).trim();
    }

    return name.isEmpty ? 'Account Holder' : name;
  }

  static String validateDisplayName(String input) {
    if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(input)) {
      throw const ProfileException('Please enter a valid display name.');
    }

    final name = input.replaceAll(RegExp(r'\s+'), ' ').trim();

    if (name.isEmpty) {
      throw const ProfileException('Please enter your display name.');
    }

    if (name.runes.length > 60) {
      throw const ProfileException('Display name cannot exceed 60 characters.');
    }

    return name;
  }

  Future<ProfileModel> _readProfile(String userId) async {
    final snapshot = await _profileRef(userId)
        .get(const GetOptions(source: Source.server));

    final user = _requireUser(userId);

    if (!snapshot.exists) {
      throw const ProfileException('Profile not found. Please refresh.');
    }

    return ProfileModel.fromFirestore(snapshot, authUser: user);
  }

  Future<ProfileModel> getOrCreateProfile(String userId) async {
    _requireUser(userId);

    try {
      await _requireUser(userId).reload();

      final user = _requireUser(userId);

      final profileRef = _profileRef(userId);

      final snapshot = await profileRef.get(
        const GetOptions(source: Source.server),
      );

      _requireUser(userId);

      if (snapshot.exists) {
        return ProfileModel.fromFirestore(
          snapshot,
          authUser: _requireUser(userId),
        );
      }

      final displayName = _getDefaultDisplayName(user);

      await _firestore.runTransaction<void>((transaction) async {
        _requireUser(userId);

        final existingProfile = await transaction.get(profileRef);

        _requireUser(userId);

        if (existingProfile.exists) {
          return;
        }

        transaction.set(profileRef, {
          'ownerUid': userId,
          'displayName': displayName,
          'photoPath': '',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

      _requireUser(userId);

      return await _readProfile(userId);
    } on ProfileException {
      rethrow;
    } on FormatException {
      throw const ProfileException('Invalid profile data received.');
    } on FirebaseAuthException catch (e) {
      throw _handleAuthError(e);
    } on FirebaseException catch (e) {
      throw _handleFirestoreError(e);
    } catch (_) {
      throw const ProfileException(
        'Unable to load your profile. Please try again.',
      );
    }
  }

  Future<ProfileModel> updateDisplayName({
    required String userId,
    required String displayName,
  }) async {
    _requireUser(userId);

    final validName = validateDisplayName(displayName);

    final profileRef = _profileRef(userId);

    try {
      await _firestore.runTransaction<void>((transaction) async {
        _requireUser(userId);

        final snapshot = await transaction.get(profileRef);

        final user = _requireUser(userId);

        final profile = ProfileModel.fromFirestore(snapshot, authUser: user);

        if (profile.displayName == validName) {
          return;
        }

        transaction.update(profileRef, {
          'displayName': validName,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

      final updated = await _readProfile(userId);

      if (updated.displayName != validName) {
        throw const ProfileException(
          'Profile changed on another request. '
          'Please refresh your profile.',
        );
      }

      return updated;
    } on ProfileException {
      rethrow;
    } on FormatException {
      throw const ProfileException('Invalid profile data received.');
    } on FirebaseAuthException catch (e) {
      throw _handleAuthError(e);
    } on FirebaseException catch (e) {
      throw _handleFirestoreError(e);
    } catch (_) {
      throw const ProfileException(
        'Unable to confirm profile changes. '
        'Please refresh before trying again.',
      );
    }
  }

  Future<ProfileModel> uploadProfilePhoto({
    required String userId,
    required Uint8List bytes,
  }) {
    return _changePhoto(userId: userId, bytes: bytes);
  }

  Future<ProfileModel> removeProfilePhoto({required String userId}) {
    return _changePhoto(userId: userId);
  }

  Future<ProfileModel> _changePhoto({
    required String userId,
    Uint8List? bytes,
  }) async {
    _requireUser(userId);

    try {
      final expectedPath = bytes == null
          ? await _photoService.removePhoto(userId: userId)
          : await _photoService.uploadPhoto(userId: userId, bytes: bytes);

      _requireUser(userId);

      final profile = await _readProfile(userId);

      if (profile.photoPath != expectedPath) {
        throw const ProfileException(
          'Photo changed on another request. '
          'Please refresh your profile.',
        );
      }

      return profile;
    } on ProfilePhotoException catch (e) {
      throw ProfileException(e.message);
    } on ProfileException {
      rethrow;
    } on FormatException {
      throw const ProfileException('Invalid profile data received.');
    } on FirebaseAuthException catch (e) {
      throw _handleAuthError(e);
    } on FirebaseException catch (e) {
      throw _handleFirestoreError(e);
    } catch (_) {
      throw const ProfileException(
        'Unable to confirm photo changes. '
        'Please refresh your profile.',
      );
    }
  }

  Future<ProfileModel> refreshProfile(String userId) =>
      getOrCreateProfile(userId);

  ProfileException _handleAuthError(FirebaseAuthException error) {
    switch (error.code) {
      case 'user-disabled':
        return const ProfileException('Your account is disabled.');

      case 'user-not-found':
      case 'user-token-expired':
      case 'invalid-user-token':
      case 'requires-recent-login':
        return const ProfileException(
          'Your session has expired. Please login again.',
        );

      case 'network-request-failed':
        return const ProfileException('Please check your internet connection.');

      case 'too-many-requests':
        return const ProfileException(
          'Too many requests. Please try again later.',
        );

      default:
        return const ProfileException('Unable to verify your account.');
    }
  }

  ProfileException _handleFirestoreError(FirebaseException error) {
    switch (error.code) {
      case 'permission-denied':
        return const ProfileException(
          'You are not allowed to access this profile.',
        );

      case 'unauthenticated':
        return const ProfileException(
          'Your session has expired. Please login again.',
        );

      case 'unavailable':
      case 'deadline-exceeded':
      case 'aborted':
        return const ProfileException(
          'Unable to confirm profile data. '
          'Please check your internet and refresh.',
        );

      case 'not-found':
        return const ProfileException('Profile not found.');

      case 'failed-precondition':
        return const ProfileException(
          'Profile service is temporarily unavailable.',
        );

      default:
        return const ProfileException(
          'Unable to manage your profile. Please try again.',
        );
    }
  }
}
