import 'package:firebase_auth/firebase_auth.dart';

import '../../transfer/repository/transfer_repository.dart';
import '../models/qr_payment_model.dart';

class QrPaymentException implements Exception {
  final String message;
  const QrPaymentException(this.message);

  @override
  String toString() => message;
}

class QrPaymentRepository {
  final TransferRepository _transferRepository;
  final FirebaseAuth _auth;

  QrPaymentRepository(this._transferRepository, this._auth);

  Future<QrPaymentModel> getMyQrCode(String userId) async {
    if (userId.isEmpty || _auth.currentUser?.uid != userId) {
      throw const QrPaymentException('Please login again.');
    }
    try {
      final transferCode = await _transferRepository.getMyTransferCode(
        publishQrName: true,
        expectedUid: userId,
      );
      if (_auth.currentUser?.uid != userId) {
        throw const QrPaymentException('Your login session has changed.');
      }
      if (!QrPaymentModel.isValidTransferCode(transferCode)) {
        throw const QrPaymentException('Invalid payment code received.');
      }
      return QrPaymentModel(transferCode: transferCode);
    } on TransferException catch (e) {
      throw QrPaymentException(e.message);
    }
  }
}
