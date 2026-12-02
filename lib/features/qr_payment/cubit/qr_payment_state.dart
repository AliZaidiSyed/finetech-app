import 'package:equatable/equatable.dart';

import '../models/qr_payment_model.dart';

enum QrPaymentStatus { initial, loading, success, failure }

class QrPaymentState extends Equatable {
  final QrPaymentStatus status;
  final QrPaymentModel? qrPayment;
  final String? errorMessage;

  const QrPaymentState({
    this.status = QrPaymentStatus.initial,
    this.qrPayment,
    this.errorMessage,
  });

  @override
  List<Object?> get props => [status, qrPayment, errorMessage];
}
