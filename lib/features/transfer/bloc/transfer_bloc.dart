import 'package:finetech_app/core/utils/validators.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../repository/transfer_repository.dart';

import 'transfer_event.dart';
import 'transfer_state.dart';

class TransferBloc extends Bloc<TransferEvent, TransferState> {
  final TransferRepository _repository;

  String? _activeRequestId;
  String? _uid;
  String? get activeRequestId => _activeRequestId;
  bool _initialized = false;
  bool get initialized => _initialized;

  bool _canRetryUnknown = false;

  bool get canRetryUnknown => _canRetryUnknown;

  TransferBloc(this._repository) : super(const TransferState()) {
    on<TransferStarted>(_onStarted);

    on<TransferPayeeSelected>(_onPayeeSelected);

    on<TransferAmountChanged>(_onAmountChanged);

    on<TransferCodeRequested>(_onCodeRequested);

    on<TransferSubmitted>(_onSubmitted);

    on<TransferStatusRequested>(_onStatusRequested);
    on<TransferCancellationRequested>(_onCancellationRequested);
  }

  bool get _preventEditing =>
      state.status == TransferStatus.loading ||
      state.status == TransferStatus.submitting ||
      state.status == TransferStatus.checking ||
      state.status == TransferStatus.unknown ||
      state.status == TransferStatus.success ||
      state.isCodeLoading;

  Future<void> _onStarted(
    TransferStarted event,
    Emitter<TransferState> emit,
  ) async {
    if (_preventEditing) return;
    _initialized = false;
    _activeRequestId = null;
    _canRetryUnknown = false;

    emit(const TransferState(status: TransferStatus.loading));

    try {
      _uid = event.userId;
      final pending = await _repository.loadPending(event.userId);
      if (pending != null) {
        _activeRequestId = pending.requestId;
        _canRetryUnknown = false;
        _initialized = true;
        emit(
          TransferState(
            status: TransferStatus.unknown,
            beneficiaries: [pending.beneficiary],
            selectedBeneficiaryId: pending.beneficiary.id,
            amount: pending.amount,
            errorMessage:
                'Previous transfer needs verification. Check status first.',
          ),
        );
        return;
      }
      if (event.qrCode != null || event.accountNumber != null) {
        final recipient = await _repository.resolveQrRecipient(
          event.userId,
          event.qrCode ?? event.accountNumber!,
          isManualTransfer: event.accountNumber != null,
        );
        _initialized = true;
        emit(
          TransferState(
            status: TransferStatus.ready,
            beneficiaries: [recipient],
            selectedBeneficiaryId: recipient.id,
          ),
        );
        return;
      }
      final beneficiaries = await _repository.getBeneficiaries(event.userId);

      _initialized = true;
      emit(
        TransferState(
          status: TransferStatus.ready,
          beneficiaries: beneficiaries,
        ),
      );
    } on TransferException catch (e) {
      emit(
        state.copyWith(status: TransferStatus.failure, errorMessage: e.message),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: TransferStatus.failure,
          errorMessage: 'Unable to load beneficiaries.',
        ),
      );
    }
  }

  void _onPayeeSelected(
    TransferPayeeSelected event,
    Emitter<TransferState> emit,
  ) {
    if (!_initialized || _preventEditing) return;

    final exists = state.beneficiaries.any(
      (beneficiary) => beneficiary.id == event.beneficiaryId,
    );

    if (!exists) return;

    emit(
      state.copyWith(
        status: TransferStatus.ready,
        selectedBeneficiaryId: event.beneficiaryId,
      ),
    );
  }

  void _onAmountChanged(
    TransferAmountChanged event,
    Emitter<TransferState> emit,
  ) {
    if (!_initialized || _preventEditing) return;

    emit(state.copyWith(status: TransferStatus.ready, amount: event.amount));
  }

  Future<void> _onCodeRequested(
    TransferCodeRequested event,
    Emitter<TransferState> emit,
  ) async {
    if (_preventEditing) return;

    emit(state.copyWith(isCodeLoading: true));

    try {
      final code = await _repository.getMyTransferCode();

      emit(state.copyWith(isCodeLoading: false, myTransferCode: code));
    } on TransferException catch (e) {
      emit(state.copyWith(isCodeLoading: false, errorMessage: e.message));
    } catch (_) {
      emit(
        state.copyWith(
          isCodeLoading: false,
          errorMessage: 'Unable to generate transfer code.',
        ),
      );
    }
  }

  Future<void> _onSubmitted(
    TransferSubmitted event,
    Emitter<TransferState> emit,
  ) async {
    if (!_initialized ||
        state.status == TransferStatus.loading ||
        state.status == TransferStatus.submitting ||
        state.status == TransferStatus.checking ||
        state.status == TransferStatus.success ||
        state.isCodeLoading) {
      return;
    }

    final wasUnknown = state.status == TransferStatus.unknown;

    if (wasUnknown &&
        (!_canRetryUnknown || _activeRequestId != event.requestId)) {
      return;
    }

    final beneficiary = state.selectedBeneficiary;

    if (beneficiary == null) {
      emit(
        state.copyWith(
          status: wasUnknown ? TransferStatus.unknown : TransferStatus.failure,
          errorMessage: 'Please select a beneficiary.',
        ),
      );

      return;
    }

    if (!AppValidators.validTransferAmount(state.amount)) {
      emit(
        state.copyWith(
          status: wasUnknown ? TransferStatus.unknown : TransferStatus.failure,

          errorMessage:
              'Amount must be between '
              'PKR 1 and 50,000.',
        ),
      );

      return;
    }

    if (!RegExp(r'^[0-9]{6}$').hasMatch(event.pin)) {
      emit(
        state.copyWith(
          status: wasUnknown ? TransferStatus.unknown : TransferStatus.failure,
          errorMessage: 'Enter a valid 6-digit transaction PIN.',
        ),
      );

      return;
    }

    final amount = state.amount;

    _activeRequestId = event.requestId;

    _canRetryUnknown = false;

    emit(state.copyWith(status: TransferStatus.submitting));

    try {
      final result = await _repository.sendMoney(
        beneficiary: beneficiary,
        amount: amount,
        requestId: event.requestId,
        pin: event.pin,
      );

      emit(state.copyWith(status: TransferStatus.success, result: result));
    } on TransferCancelledException {
      _activeRequestId = null;
      emit(
        state.copyWith(
          status: TransferStatus.cancelled,
          errorMessage: 'Transfer cancelled.',
        ),
      );
    } on TransferException catch (e) {
      final unknown = wasUnknown || e.statusUnknown;

      emit(
        state.copyWith(
          status: unknown ? TransferStatus.unknown : TransferStatus.failure,
          errorMessage: e.message,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: TransferStatus.unknown,

          errorMessage:
              'Unable to confirm transfer. '
              'Check status before retrying.',
        ),
      );
    }
  }

  Future<void> _onStatusRequested(
    TransferStatusRequested event,
    Emitter<TransferState> emit,
  ) async {
    if (state.status != TransferStatus.unknown ||
        event.requestId != _activeRequestId) {
      return;
    }

    _canRetryUnknown = false;

    emit(state.copyWith(status: TransferStatus.checking));

    try {
      final result = await _repository.checkStatus(event.requestId, uid: _uid!);

      if (result != null) {
        emit(state.copyWith(status: TransferStatus.success, result: result));
      } else {
        _canRetryUnknown = true;

        emit(
          state.copyWith(
            status: TransferStatus.unknown,

            errorMessage:
                'Transfer is not confirmed yet. '
                'Check again or retry the same request.',
          ),
        );
      }
    } on TransferCancelledException {
      _activeRequestId = null;
      emit(
        state.copyWith(
          status: TransferStatus.cancelled,
          errorMessage: 'Transfer cancelled.',
        ),
      );
    } on TransferException catch (e) {
      emit(
        state.copyWith(status: TransferStatus.unknown, errorMessage: e.message),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: TransferStatus.unknown,
          errorMessage: 'Unable to check transfer status.',
        ),
      );
    }
  }

  Future<void> _onCancellationRequested(
    TransferCancellationRequested event,
    Emitter<TransferState> emit,
  ) async {
    if (state.status != TransferStatus.unknown ||
        event.requestId != _activeRequestId ||
        _uid == null) {
      return;
    }
    _canRetryUnknown = false;
    emit(state.copyWith(status: TransferStatus.checking));
    try {
      final result = await _repository.cancelPending(
        event.requestId,
        uid: _uid!,
      );
      if (result == null) {
        _activeRequestId = null;
        emit(
          state.copyWith(
            status: TransferStatus.cancelled,
            errorMessage: 'Transfer cancelled.',
          ),
        );
      } else {
        emit(state.copyWith(status: TransferStatus.success, result: result));
      }
    } catch (_) {
      emit(
        state.copyWith(
          status: TransferStatus.unknown,
          errorMessage: 'Cancellation not confirmed. Check status again.',
        ),
      );
    }
  }

  Future<void> acknowledgeSuccess() async {
    final uid = _uid;
    final id = _activeRequestId;
    if (state.status != TransferStatus.success || uid == null || id == null) {
      return;
    }
    await _repository.acknowledgeTransfer(uid, id);
  }
}
