import 'package:flutter_bloc/flutter_bloc.dart';

import '../repository/account_repository.dart';
import 'account_state.dart';

class AccountCubit extends Cubit<AccountState> {
  final AccountRepository _repository;

  AccountCubit(this._repository) : super(const AccountState());

  Future<void> loadAccount(String userId) async {
    if (isClosed) return;

    emit(const AccountState(status: AccountStatus.loading));

    try {
      final account = await _repository.getOrCreateAccount(userId);

      if (isClosed) return;

      emit(AccountState(status: AccountStatus.success, account: account));
    } catch (_) {
      if (isClosed) return;

      emit(
        const AccountState(
          status: AccountStatus.failure,
          errorMessage: 'Unable to load account.',
        ),
      );
    }
  }
}
