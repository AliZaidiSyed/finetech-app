import 'package:finetech_app/core/constants/firestore_collections.dart';

import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/card_model.dart';

class CardException implements Exception {
  final String message;

  const CardException(this.message);

  @override
  String toString() => message;
}

class CardRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CardRepository(this._firestore, this._auth);

  String? get currentUserId => _auth.currentUser?.uid;

  Stream<String?> get authUserIds =>
      _auth.authStateChanges().map((user) => user?.uid).distinct();

  User _requireUser(String userId) {
    final user = _auth.currentUser;

    if (user == null || userId.isEmpty || user.uid != userId) {
      throw const CardException('Please login again.');
    }

    return user;
  }

  DocumentReference<Map<String, dynamic>> _cardRef(String userId) {
    _requireUser(userId);

    return _firestore.collection(FirestoreCollections.virtualCards).doc(userId);
  }

  String _generateLastFour() {
    final random = Random.secure();

    return random.nextInt(10000).toString().padLeft(4, '0');
  }

  String _getCardholderName(User user) {
    String name = user.displayName?.trim() ?? '';

    if (name.isEmpty) {
      final email = user.email ?? '';

      name = email.split('@').first;
    }

    name = name.replaceAll(RegExp(r'\s+'), ' ').trim().toUpperCase();

    if (name.isEmpty) {
      name = 'CARD HOLDER';
    }

    if (name.runes.length > 60) {
      name = String.fromCharCodes(name.runes.take(60));
    }

    return name;
  }

  Future<CardModel?> getCard(String userId) async {
    _requireUser(userId);

    try {
      final snapshot = await _cardRef(userId)
          .get(const GetOptions(source: Source.server));

      _requireUser(userId);

      if (!snapshot.exists) {
        return null;
      }

      return CardModel.fromFirestore(snapshot);
    } on CardException {
      rethrow;
    } on FormatException {
      throw const CardException('Invalid virtual card data received.');
    } on FirebaseException catch (e) {
      throw _handleFirestoreError(e);
    } catch (_) {
      throw const CardException('Unable to load your virtual card.');
    }
  }

  Future<CardModel> createCard(String userId) async {
    final user = _requireUser(userId);

    final cardRef = _cardRef(userId);

    final cardholderName = _getCardholderName(user);

    final lastFour = _generateLastFour();

    try {
      await _firestore.runTransaction<void>((transaction) async {
        _requireUser(userId);

        final snapshot = await transaction.get(cardRef);

        _requireUser(userId);

        if (snapshot.exists) {
          return;
        }

        transaction.set(cardRef, {
          'ownerUid': userId,
          'cardholderName': cardholderName,
          'lastFour': lastFour,
          'isDemo': true,
          'isFrozen': false,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

      _requireUser(userId);

      final card = await getCard(userId);

      if (card == null) {
        throw const CardException(
          'Unable to confirm card creation. '
          'Please reload your card.',
        );
      }

      return card;
    } on CardException {
      rethrow;
    } on FirebaseException catch (e) {
      throw _handleFirestoreError(e);
    } catch (_) {
      throw const CardException(
        'Unable to confirm card creation. '
        'Please reload before trying again.',
      );
    }
  }

  Future<CardModel> setFrozenStatus({
    required String userId,
    required bool isFrozen,
  }) async {
    _requireUser(userId);

    final cardRef = _cardRef(userId);

    try {
      await _firestore.runTransaction<void>((transaction) async {
        _requireUser(userId);

        final snapshot = await transaction.get(cardRef);

        _requireUser(userId);

        if (!snapshot.exists) {
          throw const CardException('Virtual card not found.');
        }

        final currentCard = CardModel.fromFirestore(snapshot);

        if (currentCard.ownerUid != userId || !currentCard.isDemo) {
          throw const CardException('You cannot manage this card.');
        }

        if (currentCard.isFrozen == isFrozen) {
          return;
        }

        transaction.update(cardRef, {
          'isFrozen': isFrozen,

          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

      _requireUser(userId);

      final updatedCard = await getCard(userId);

      if (updatedCard == null) {
        throw const CardException('Unable to confirm card status.');
      }

      if (updatedCard.isFrozen != isFrozen) {
        throw const CardException(
          'Card status changed on another request. '
          'Please refresh your card.',
        );
      }

      return updatedCard;
    } on CardException {
      rethrow;
    } on FormatException {
      throw const CardException('Invalid virtual card data received.');
    } on FirebaseException catch (e) {
      throw _handleFirestoreError(e);
    } catch (_) {
      throw const CardException(
        'Unable to confirm card status. '
        'Please refresh before trying again.',
      );
    }
  }

  Future<CardModel> freezeCard(String userId) =>
      setFrozenStatus(userId: userId, isFrozen: true);

  Future<CardModel> unfreezeCard(String userId) =>
      setFrozenStatus(userId: userId, isFrozen: false);

  CardException _handleFirestoreError(FirebaseException error) {
    switch (error.code) {
      case 'permission-denied':
        return const CardException(
          'Card access denied. '
          'Please check your account and permissions.',
        );

      case 'unauthenticated':
        return const CardException(
          'Your session has expired. '
          'Please login again.',
        );

      case 'unavailable':
      case 'deadline-exceeded':
        return const CardException(
          'Unable to confirm the request. '
          'Please check your internet and refresh.',
        );

      case 'aborted':
        return const CardException(
          'Unable to confirm the request. '
          'Please reload your virtual card.',
        );

      case 'not-found':
        return const CardException('Virtual card not found.');

      case 'failed-precondition':
        return const CardException(
          'Virtual card service is temporarily unavailable.',
        );

      default:
        return const CardException(
          'Unable to complete card request. '
          'Please refresh and try again.',
        );
    }
  }
}
