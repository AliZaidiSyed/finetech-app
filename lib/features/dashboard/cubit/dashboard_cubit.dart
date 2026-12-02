import 'package:flutter_bloc/flutter_bloc.dart';

import '../../settings/repository/settings_repository.dart';

import '../repository/dashboard_repository.dart';

import 'dashboard_state.dart';

class DashboardCubit extends Cubit<DashboardState> {
  final DashboardRepository _repository;

  final SettingsRepository _settingsRepository;

  String? _activeUserId;

  int _requestVersion = 0;

  bool _preferenceLoaded = false;

  DashboardCubit(this._repository, this._settingsRepository)
    : super(const DashboardState(isBalanceVisible: false));

  bool _canApplyResponse(int version, String userId) =>
      !isClosed &&
      version == _requestVersion &&
      _activeUserId == userId &&
      _repository.currentUserId == userId;

  Future<void> loadDashboard(String userId) async {
    if (isClosed) return;

    final version = ++_requestVersion;

    if (userId.isEmpty || _repository.currentUserId != userId) {
      _activeUserId = null;

      _preferenceLoaded = false;

      emit(
        const DashboardState(
          status: DashboardStatus.failure,
          isBalanceVisible: false,
          errorMessage: 'Please login again.',
        ),
      );

      return;
    }

    final sameUser = _activeUserId == userId;

    if (!sameUser) {
      _preferenceLoaded = false;
    }

    _activeUserId = userId;

    if (sameUser) {
      emit(state.copyWith(status: DashboardStatus.loading));
    } else {
      emit(
        const DashboardState(
          status: DashboardStatus.loading,
          isBalanceVisible: false,
        ),
      );
    }

    if (!_preferenceLoaded) {
      bool hideBalance = true;

      try {
        hideBalance = await _settingsRepository.getHideBalance();
      } catch (_) {}

      if (!_canApplyResponse(version, userId)) {
        return;
      }

      _preferenceLoaded = true;

      emit(state.copyWith(isBalanceVisible: !hideBalance));
    }

    try {
      final dashboardData = await _repository.getDashboardData(userId: userId);

      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        state.copyWith(status: DashboardStatus.success, data: dashboardData),
      );
    } catch (_) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        state.copyWith(
          status: DashboardStatus.failure,

          errorMessage:
              'Unable to refresh dashboard. '
              'Please try again.',
        ),
      );
    }
  }

  void toggleBalanceVisibility() {
    if (isClosed ||
        !_preferenceLoaded ||
        _activeUserId == null ||
        _repository.currentUserId != _activeUserId) {
      return;
    }

    emit(state.copyWith(isBalanceVisible: !state.isBalanceVisible));
  }
}
