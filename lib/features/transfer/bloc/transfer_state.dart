import 'package:equatable/equatable.dart';

import '../../beneficiaries/models/beneficiary_model.dart';
import '../models/transfer_model.dart';

enum TransferStatus {
  initial,
  loading,
  ready,
  submitting,
  checking,
  success,
  failure,
  unknown,
  cancelled,
}

class TransferState extends Equatable {
  final TransferStatus status;
  final List<BeneficiaryModel> beneficiaries;
  final String? selectedBeneficiaryId;
  final int amount;
  final String? myTransferCode;
  final bool isCodeLoading;
  final TransferModel? result;
  final String? errorMessage;

  const TransferState({
    this.status = TransferStatus.initial,
    this.beneficiaries = const [],
    this.selectedBeneficiaryId,
    this.amount = 0,
    this.myTransferCode,
    this.isCodeLoading = false,
    this.result,
    this.errorMessage,
  });

  BeneficiaryModel? get selectedBeneficiary {
    for (final item in beneficiaries) {
      if (item.id == selectedBeneficiaryId) {
        return item;
      }
    }
    return null;
  }

  TransferState copyWith({
    TransferStatus? status,
    List<BeneficiaryModel>? beneficiaries,
    String? selectedBeneficiaryId,
    int? amount,
    String? myTransferCode,
    bool? isCodeLoading,
    TransferModel? result,
    String? errorMessage,
  }) {
    return TransferState(
      status: status ?? this.status,
      beneficiaries: beneficiaries ?? this.beneficiaries,
      selectedBeneficiaryId:
          selectedBeneficiaryId ?? this.selectedBeneficiaryId,
      amount: amount ?? this.amount,
      myTransferCode: myTransferCode ?? this.myTransferCode,
      isCodeLoading: isCodeLoading ?? this.isCodeLoading,
      result: result ?? this.result,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    beneficiaries,
    selectedBeneficiaryId,
    amount,
    myTransferCode,
    isCodeLoading,
    result,
    errorMessage,
  ];
}
