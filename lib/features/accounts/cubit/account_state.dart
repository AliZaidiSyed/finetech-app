import 'package:equatable/equatable.dart';
import 'package:finetech_app/features/accounts/models/account_model.dart';

enum AccountStatus { initial, loading, success, failure }

class AccountState extends Equatable {
  final AccountStatus status;
  final AccountModel? account;
  final String? errorMessage;

  const AccountState({
    this.status = AccountStatus.initial,
    this.account,
    this.errorMessage,
  });

  @override
  List<Object?> get props => [status, account, errorMessage];
}
