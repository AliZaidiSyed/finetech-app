import '../constants/app_constants.dart';

class AppValidators {
  AppValidators._();

  static String? email(String? value) {
    final email = value?.trim() ?? '';

    if (!email.contains('@') || !email.contains('.')) {
      return 'Enter a valid email';
    }

    return null;
  }

  static bool validTransferAmount(int? amount) =>
      amount != null &&
      amount >= AppConstants.minTransferAmount &&
      amount <= AppConstants.maxTransferAmount;
}
