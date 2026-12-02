import 'package:equatable/equatable.dart';

import '../models/financial_analytics_model.dart';

enum FinancialAnalyticsStatus { initial, loading, ready, failure }

class FinancialAnalyticsState extends Equatable {
  final FinancialAnalyticsStatus status;

  final AnalyticsPeriod period;

  final FinancialAnalyticsModel? analytics;

  final String? errorMessage;

  const FinancialAnalyticsState({
    this.status = FinancialAnalyticsStatus.initial,
    this.period = AnalyticsPeriod.monthly,
    this.analytics,
    this.errorMessage,
  });

  bool get isInitial => status == FinancialAnalyticsStatus.initial;

  bool get isLoading => status == FinancialAnalyticsStatus.loading;

  bool get isReady => status == FinancialAnalyticsStatus.ready;

  bool get isFailure => status == FinancialAnalyticsStatus.failure;

  bool get hasTransactions => analytics?.hasTransactions ?? false;

  int get totalAdded => analytics?.totalAdded ?? 0;

  int get totalReceived => analytics?.totalReceived ?? 0;

  int get totalSent => analytics?.totalSent ?? 0;

  int get totalInflow => analytics?.totalInflow ?? 0;

  int get totalOutflow => analytics?.totalOutflow ?? 0;

  int get netInflow => analytics?.netInflow ?? 0;

  int get transactionCount => analytics?.transactionCount ?? 0;

  List<AnalyticsChartItem> get chartItems => analytics?.chartItems ?? const [];

  @override
  List<Object?> get props => [status, period, analytics, errorMessage];
}
