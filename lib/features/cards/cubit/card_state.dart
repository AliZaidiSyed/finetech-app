import 'package:equatable/equatable.dart';

import '../models/card_model.dart';

enum CardStatus { initial, loading, creating, updating, success, failure }

class CardState extends Equatable {
  final CardStatus status;

  final CardModel? card;

  final String? errorMessage;

  const CardState({
    this.status = CardStatus.initial,
    this.card,
    this.errorMessage,
  });

  bool get isLoading => status == CardStatus.loading;

  bool get isCreating => status == CardStatus.creating;

  bool get isUpdating => status == CardStatus.updating;

  bool get isBusy => isLoading || isCreating || isUpdating;

  bool get hasCard => card != null;

  bool get isEmpty => status == CardStatus.success && card == null;

  bool get canCreateCard => status == CardStatus.success && card == null;

  bool get canFreezeCard =>
      status == CardStatus.success &&
      card != null &&
      !card!.isFrozen &&
      !card!.isExpired;

  bool get canUnfreezeCard =>
      status == CardStatus.success &&
      card != null &&
      card!.isFrozen &&
      !card!.isExpired;

  CardState copyWith({
    CardStatus? status,
    CardModel? card,
    bool clearCard = false,
    String? errorMessage,
  }) {
    return CardState(
      status: status ?? this.status,
      card: clearCard ? null : card ?? this.card,
      errorMessage: errorMessage,
    );
  }

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [status, card, errorMessage];
}
