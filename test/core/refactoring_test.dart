import 'package:flutter_test/flutter_test.dart';

import 'package:finetech_app/core/constants/app_constants.dart';
import 'package:finetech_app/core/utils/validators.dart';
import 'package:finetech_app/core/utils/formatters.dart';

void main() {
  group('Transfer amount validation', () {
    test('Minimum transfer amount is valid', () {
      expect(
        AppValidators.validTransferAmount(AppConstants.minTransferAmount),
        isTrue,
      );
    });

    test('Maximum transfer amount is valid', () {
      expect(
        AppValidators.validTransferAmount(AppConstants.maxTransferAmount),
        isTrue,
      );
    });

    test('Zero amount is rejected', () {
      expect(AppValidators.validTransferAmount(0), isFalse);
    });

    test('Negative amount is rejected', () {
      expect(AppValidators.validTransferAmount(-100), isFalse);
    });

    test('Amount above maximum is rejected', () {
      expect(AppValidators.validTransferAmount(50001), isFalse);
    });

    test('Null amount is rejected', () {
      expect(AppValidators.validTransferAmount(null), isFalse);
    });
  });

  group('Email validation', () {
    test('Valid email is accepted', () {
      expect(AppValidators.email('user@example.com'), isNull);
    });

    test('Empty email is rejected', () {
      expect(AppValidators.email(''), isNotNull);
    });

    test('Invalid email is rejected', () {
      expect(AppValidators.email('invalidemail'), isNotNull);
    });
  });

  group('Amount formatting', () {
    test('Zero amount', () {
      expect(AppFormatters.amount(0), '0.00');
    });

    test('Decimal amount', () {
      expect(AppFormatters.amount(1234.5), '1,234.50');
    });

    test('Maximum transfer amount', () {
      expect(AppFormatters.amount(50000), '50,000.00');
    });
  });
}
