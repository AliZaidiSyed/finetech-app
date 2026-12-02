import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/beneficiary_model.dart';
import '../repository/beneficiary_repository.dart';
import 'beneficiary_state.dart';

class BeneficiaryCubit extends Cubit<BeneficiaryState> {
  final BeneficiaryRepository _repository;

  StreamSubscription<List<BeneficiaryModel>>? _subscription;

  BeneficiaryCubit(this._repository) : super(const BeneficiaryState());

  Future<void> loadBeneficiaries(String uid) async {
    await _subscription?.cancel();

    if (isClosed) return;

    emit(state.copyWith(status: BeneficiaryStatus.loading));

    try {
      _subscription = _repository
          .watchBeneficiaries(uid)
          .listen(
            (items) {
              if (isClosed) return;

              emit(
                state.copyWith(
                  status: BeneficiaryStatus.success,
                  beneficiaries: items,
                ),
              );
            },
            onError: (Object error) {
              if (isClosed) return;

              emit(
                state.copyWith(
                  status: BeneficiaryStatus.failure,
                  errorMessage: 'Unable to load beneficiaries.',
                ),
              );
            },
          );
    } catch (_) {
      if (isClosed) return;

      emit(
        state.copyWith(
          status: BeneficiaryStatus.failure,
          errorMessage: 'Unable to start beneficiaries list.',
        ),
      );
    }
  }

  Future<bool> saveBeneficiary({
    required String uid,
    String? beneficiaryId,
    required String name,
    required String bankName,
    required String accountNumber,
  }) async {
    if (state.isSaving) return false;

    emit(state.copyWith(isSaving: true));

    try {
      if (beneficiaryId == null) {
        await _repository.addBeneficiary(
          uid: uid,
          name: name,
          bankName: bankName,
          accountNumber: accountNumber,
        );
      } else {
        await _repository.updateBeneficiary(
          uid: uid,
          beneficiaryId: beneficiaryId,
          name: name,
          bankName: bankName,
          accountNumber: accountNumber,
        );
      }

      if (isClosed) return false;

      emit(state.copyWith(isSaving: false));

      return true;
    } catch (_) {
      if (isClosed) return false;

      emit(
        state.copyWith(
          isSaving: false,
          errorMessage: 'Could not save beneficiary. Please try again.',
        ),
      );

      return false;
    }
  }

  Future<bool> removeBeneficiary({
    required String uid,
    required String beneficiaryId,
  }) async {
    if (state.deletingId != null) return false;

    emit(state.copyWith(deletingId: beneficiaryId));

    try {
      await _repository.deleteBeneficiary(
        uid: uid,
        beneficiaryId: beneficiaryId,
      );

      if (isClosed) return false;

      emit(state.copyWith(deletingId: null));
      return true;
    } catch (_) {
      if (isClosed) return false;

      emit(
        state.copyWith(
          deletingId: null,
          errorMessage: 'Could not delete beneficiary.',
        ),
      );

      return false;
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
