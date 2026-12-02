import 'package:equatable/equatable.dart';

class QrPaymentModel extends Equatable {
  final String transferCode;

  const QrPaymentModel({required this.transferCode});

  static const String prefix = 'finetech:pay:v1:';

  static bool isValidTransferCode(String code) =>
      code.length == 24 && RegExp(r'^FT[A-F0-9]{22}$').hasMatch(code);

  String get qrData => '$prefix$transferCode';

  factory QrPaymentModel.fromQrData(String data) {
    if (!data.startsWith(prefix)) {
      throw const FormatException('Invalid payment QR code.');
    }

    final code = data.substring(prefix.length);

    if (!isValidTransferCode(code)) {
      throw const FormatException('Invalid transfer code.');
    }

    return QrPaymentModel(transferCode: code);
  }

  @override
  List<Object?> get props => [transferCode];
}
