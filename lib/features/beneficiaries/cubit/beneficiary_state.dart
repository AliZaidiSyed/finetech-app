import 'package:equatable/equatable.dart';

import '../models/beneficiary_model.dart';

enum BeneficiaryStatus { initial, loading, success, failure }

class BeneficiaryState extends Equatable {
  final BeneficiaryStatus status;
  final List<BeneficiaryModel> beneficiaries;
  final bool isSaving;
  final String? deletingId;
  final String? errorMessage;

  const BeneficiaryState({
    this.status = BeneficiaryStatus.initial,
    this.beneficiaries = const [],
    this.isSaving = false,
    this.deletingId,
    this.errorMessage,
  });

  BeneficiaryState copyWith({
    BeneficiaryStatus? status,
    List<BeneficiaryModel>? beneficiaries,
    bool? isSaving,
    String? deletingId,
    String? errorMessage,
  }) {
    return BeneficiaryState(
      status: status ?? this.status,
      beneficiaries: beneficiaries ?? this.beneficiaries,
      isSaving: isSaving ?? this.isSaving,
      deletingId: deletingId,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    beneficiaries,
    isSaving,
    deletingId,
    errorMessage,
  ];
}
