import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/financial_analytics_model.dart';

import '../repository/financial_analytics_repository.dart';

import 'financial_analytics_state.dart';

class FinancialAnalyticsCubit extends Cubit<FinancialAnalyticsState> {
  final FinancialAnalyticsRepository _repository;

  late final StreamSubscription<String?> _authSubscription;

  String? _userId;

  int _requestVersion = 0;

  bool _closing = false;

  FinancialAnalyticsCubit(this._repository)
    : super(const FinancialAnalyticsState()) {
    // Clear private analytics when login changes.
    _authSubscription = _repository.authUserIds.listen(
      _handleAuthChange,

      onError: (Object error) {
        _clearSession();
      },
    );
  }

  // Verify that analytics belong to the active user.
  bool ownsSession(String userId) {
    return !_closing &&
        !isClosed &&
        userId.isNotEmpty &&
        _userId == userId &&
        _repository.currentUserId == userId;
  }

  // Handle logout or account switching.
  void _handleAuthChange(String? uid) {
    if (_closing || isClosed) return;

    if (_userId != null &&
        (uid != _userId || _repository.currentUserId != _userId)) {
      _clearSession();
    }
  }

  // Remove previous account data.
  void _clearSession() {
    if (_closing || isClosed) return;

    _requestVersion++;

    _userId = null;

    emit(const FinancialAnalyticsState());
  }

  // Load analytics when opening the screen.
  Future<void> load(
    String userId, {
    AnalyticsPeriod period = AnalyticsPeriod.monthly,
  }) async {
    if (_closing || isClosed) return;

    if (userId.isEmpty || _repository.currentUserId != userId) {
      _requestVersion++;

      _userId = null;

      emit(
        FinancialAnalyticsState(
          status: FinancialAnalyticsStatus.failure,

          period: period,

          errorMessage: 'Please login again.',
        ),
      );

      return;
    }

    _userId = userId;

    await _fetchAnalytics(period);
  }

  // Change weekly, monthly or yearly filter.
  Future<void> selectPeriod(AnalyticsPeriod period) async {
    final userId = _userId;

    if (userId == null || !ownsSession(userId)) {
      _clearSession();

      return;
    }

    if (period == state.period && (state.isReady || state.isLoading)) {
      return;
    }

    await _fetchAnalytics(period);
  }

  // Reload the currently selected period.
  Future<void> refresh() async {
    final userId = _userId;

    if (userId == null || !ownsSession(userId)) {
      _clearSession();

      return;
    }

    if (state.isLoading) return;

    await _fetchAnalytics(state.period);
  }

  // Check whether the API response is still relevant.
  bool _isCurrentRequest(String userId, int version) {
    return ownsSession(userId) && version == _requestVersion;
  }

  // Load data through the repository.
  Future<void> _fetchAnalytics(AnalyticsPeriod period) async {
    final userId = _userId;

    if (userId == null || !ownsSession(userId)) {
      return;
    }

    // A newer request invalidates older responses.
    final version = ++_requestVersion;

    emit(
      FinancialAnalyticsState(
        status: FinancialAnalyticsStatus.loading,

        period: period,
      ),
    );

    try {
      final analytics = await _repository.getAnalytics(
        userId: userId,
        period: period,
      );

      // Ignore responses from an old filter or session.
      if (!_isCurrentRequest(userId, version)) {
        return;
      }

      emit(
        FinancialAnalyticsState(
          status: FinancialAnalyticsStatus.ready,

          period: period,

          analytics: analytics,
        ),
      );
    } on FinancialAnalyticsException catch (error) {
      if (!_isCurrentRequest(userId, version)) {
        return;
      }

      emit(
        FinancialAnalyticsState(
          status: FinancialAnalyticsStatus.failure,

          period: period,

          errorMessage: error.message,
        ),
      );
    } catch (_) {
      if (!_isCurrentRequest(userId, version)) {
        return;
      }

      emit(
        FinancialAnalyticsState(
          status: FinancialAnalyticsStatus.failure,

          period: period,

          errorMessage: 'Unable to load financial analytics.',
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    _closing = true;

    _requestVersion++;

    _userId = null;

    await _authSubscription.cancel();

    await super.close();
  }
}
