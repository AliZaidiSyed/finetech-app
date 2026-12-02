import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences {
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  static const String _hideBalanceKey = 'finetech_hide_balance_by_default';

  Future<bool> getHideBalance() async =>
      await _preferences.getBool(_hideBalanceKey) ?? false;

  Future<void> setHideBalance(bool value) =>
      _preferences.setBool(_hideBalanceKey, value);
}
