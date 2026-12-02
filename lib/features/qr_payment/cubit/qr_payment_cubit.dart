import 'package:flutter_bloc/flutter_bloc.dart';

import '../repository/qr_payment_repository.dart';
import 'qr_payment_state.dart';

class QrPaymentCubit extends Cubit<QrPaymentState> {
  final QrPaymentRepository _repository;

  QrPaymentCubit(this._repository) : super(const QrPaymentState());

  Future<void> loadMyQrCode(String userId) async {
    if (isClosed || state.status == QrPaymentStatus.loading) {
      return;
    }

    emit(const QrPaymentState(status: QrPaymentStatus.loading));

    try {
      final qrPayment = await _repository.getMyQrCode(userId);

      if (isClosed) return;

      emit(
        QrPaymentState(status: QrPaymentStatus.success, qrPayment: qrPayment),
      );
    } on QrPaymentException catch (e) {
      if (isClosed) return;

      emit(
        QrPaymentState(
          status: QrPaymentStatus.failure,
          errorMessage: e.message,
        ),
      );
    } catch (_) {
      if (isClosed) return;

      emit(
        const QrPaymentState(
          status: QrPaymentStatus.failure,
          errorMessage: 'Unable to generate QR code. Please try again.',
        ),
      );
    }
  }
}
