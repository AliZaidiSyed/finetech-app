import 'package:equatable/equatable.dart';

import '../../accounts/models/account_model.dart';
import '../models/add_money_model.dart';

enum AddMoneyStatus { initial, loading, ready, failure }

class AddMoneyState extends Equatable {
  final AddMoneyStatus status;
  final AccountModel? account;
  final AddMoneyModel form;
  final String? errorMessage;
  final bool hasPending;

  const AddMoneyState({
    this.status = AddMoneyStatus.initial,
    this.account,
    this.form = const AddMoneyModel(),
    this.errorMessage,
    this.hasPending = false,
  });

  bool get isLoading => status == AddMoneyStatus.loading;

  bool get isReady => status == AddMoneyStatus.ready;

  double? get balance => account?.balance;

  int get amount => form.amount;

  bool get isValidAmount => form.isValidAmount;

  bool get canContinue => isReady && account != null && isValidAmount;

  AddMoneyState copyWith({
    AddMoneyStatus? status,
    AccountModel? account,
    AddMoneyModel? form,
    String? errorMessage,
    bool? hasPending,
    bool clearAccount = false,
  }) {
    return AddMoneyState(
      status: status ?? this.status,
      account: clearAccount ? null : account ?? this.account,
      form: form ?? this.form,
      errorMessage: errorMessage,
      hasPending: hasPending ?? this.hasPending,
    );
  }

  @override
  List<Object?> get props => [status, account, form, errorMessage, hasPending];
}
