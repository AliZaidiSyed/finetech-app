import 'package:equatable/equatable.dart';

enum SettingsStatus {
  idle,
  loading,
  savingPreference,
  checkingPin,
  changingPassword,
}

class SettingsState extends Equatable {
  final SettingsStatus status;

  final bool? hideBalance;

  final String? errorMessage;

  const SettingsState({
    this.status = SettingsStatus.idle,
    this.hideBalance,
    this.errorMessage,
  });

  bool get isBusy => status != SettingsStatus.idle;

  bool get isLoading => status == SettingsStatus.loading;

  bool get isSavingPreference => status == SettingsStatus.savingPreference;

  bool get isCheckingPin => status == SettingsStatus.checkingPin;

  bool get isChangingPassword => status == SettingsStatus.changingPassword;

  bool get hasPreferences => hideBalance != null;

  SettingsState copyWith({
    SettingsStatus? status,
    bool? hideBalance,
    String? errorMessage,
  }) {
    return SettingsState(
      status: status ?? this.status,
      hideBalance: hideBalance ?? this.hideBalance,
      errorMessage: errorMessage,
    );
  }

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [status, hideBalance, errorMessage];
}
