import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../repository/card_repository.dart';

import 'card_state.dart';

class CardCubit extends Cubit<CardState> {
  final CardRepository _repository;

  String? _activeUserId;

  int _requestVersion = 0;

  bool _isClosing = false;

  late final StreamSubscription<String?> _authSubscription;

  CardCubit(this._repository) : super(const CardState()) {
    _authSubscription = _repository.authUserIds.listen(
      _onAuthChanged,

      onError: (Object _) {
        _clearSession();
      },
    );
  }

  void _onAuthChanged(String? userId) {
    if (isClosed || _isClosing) {
      return;
    }

    if (_activeUserId != null && userId != _activeUserId) {
      _clearSession();
    }
  }

  void _clearSession() {
    if (isClosed || _isClosing) {
      return;
    }

    _requestVersion++;

    _activeUserId = null;

    emit(
      const CardState(
        status: CardStatus.failure,

        errorMessage:
            'Your session has changed. '
            'Please login again.',
      ),
    );
  }

  bool ownsSession(String userId) =>
      !isClosed &&
      !_isClosing &&
      userId.isNotEmpty &&
      _activeUserId == userId &&
      _repository.currentUserId == userId;

  bool _canApplyResponse(int version, String userId) =>
      ownsSession(userId) && version == _requestVersion;

  Future<void> loadCard(String userId) async {
    if (isClosed || _isClosing) {
      return;
    }

    if (userId.isEmpty || _repository.currentUserId != userId) {
      _clearSession();
      return;
    }

    if (state.isBusy && _activeUserId == userId) {
      return;
    }

    final version = ++_requestVersion;

    _activeUserId = userId;

    emit(const CardState(status: CardStatus.loading));

    try {
      final card = await _repository.getCard(userId);

      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(CardState(status: CardStatus.success, card: card));
    } on CardException catch (e) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(CardState(status: CardStatus.failure, errorMessage: e.message));
    } catch (_) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        const CardState(
          status: CardStatus.failure,

          errorMessage:
              'Unable to load virtual card. '
              'Please try again.',
        ),
      );
    }
  }

  Future<void> createCard() async {
    if (isClosed || _isClosing || !state.canCreateCard) {
      return;
    }

    final userId = _activeUserId;

    if (userId == null || !ownsSession(userId)) {
      _clearSession();
      return;
    }

    final version = ++_requestVersion;

    emit(const CardState(status: CardStatus.creating));

    try {
      final card = await _repository.createCard(userId);

      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(CardState(status: CardStatus.success, card: card));
    } on CardException catch (e) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(CardState(status: CardStatus.failure, errorMessage: e.message));
    } catch (_) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        const CardState(
          status: CardStatus.failure,

          errorMessage:
              'Unable to confirm card creation. '
              'Please reload your card.',
        ),
      );
    }
  }

  Future<void> freezeCard() async {
    if (isClosed || _isClosing || !state.canFreezeCard) {
      return;
    }

    await _updateFrozenStatus(isFrozen: true);
  }

  Future<void> unfreezeCard() async {
    if (isClosed || _isClosing || !state.canUnfreezeCard) {
      return;
    }

    await _updateFrozenStatus(isFrozen: false);
  }

  Future<void> _updateFrozenStatus({required bool isFrozen}) async {
    if (isClosed || _isClosing || state.isBusy) {
      return;
    }

    final userId = _activeUserId;

    final currentCard = state.card;

    if (userId == null || !ownsSession(userId)) {
      _clearSession();
      return;
    }

    if (currentCard == null ||
        currentCard.ownerUid != userId ||
        currentCard.isExpired) {
      return;
    }

    if (currentCard.isFrozen == isFrozen) {
      return;
    }

    final version = ++_requestVersion;

    emit(state.copyWith(status: CardStatus.updating));

    try {
      final updatedCard = isFrozen
          ? await _repository.freezeCard(userId)
          : await _repository.unfreezeCard(userId);

      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(CardState(status: CardStatus.success, card: updatedCard));
    } on CardException catch (e) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(CardState(status: CardStatus.failure, errorMessage: e.message));
    } catch (_) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        const CardState(
          status: CardStatus.failure,

          errorMessage:
              'Unable to confirm card status. '
              'Please refresh your card.',
        ),
      );
    }
  }

  Future<void> refreshCard() async {
    if (isClosed || _isClosing || state.isBusy) {
      return;
    }

    final userId = _activeUserId;

    if (userId == null || !ownsSession(userId)) {
      _clearSession();
      return;
    }

    await loadCard(userId);
  }

  @override
  Future<void> close() async {
    _isClosing = true;

    _requestVersion++;

    _activeUserId = null;

    await _authSubscription.cancel();

    return super.close();
  }
}
