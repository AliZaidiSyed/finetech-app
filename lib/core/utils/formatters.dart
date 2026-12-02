import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static String amount(num value) => NumberFormat.decimalPatternDigits(
    locale: 'en_US',
    decimalDigits: 2,
  ).format(value);
}
