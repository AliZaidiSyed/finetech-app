import 'package:equatable/equatable.dart';

import '../../transactions/models/transaction_model.dart';

enum AnalyticsPeriod { weekly, monthly, yearly }

// Selected date range.
class AnalyticsDateRange extends Equatable {
  final AnalyticsPeriod period;
  final DateTime start;
  final DateTime end;

  const AnalyticsDateRange({
    required this.period,
    required this.start,
    required this.end,
  });

  factory AnalyticsDateRange.current(AnalyticsPeriod period, {DateTime? now}) {
    final today = (now ?? DateTime.now()).toLocal();

    switch (period) {
      case AnalyticsPeriod.weekly:
        final monday = DateTime(
          today.year,
          today.month,
          today.day - today.weekday + 1,
        );

        return AnalyticsDateRange(
          period: period,
          start: monday,
          end: DateTime(monday.year, monday.month, monday.day + 7),
        );

      case AnalyticsPeriod.monthly:
        return AnalyticsDateRange(
          period: period,
          start: DateTime(today.year, today.month),
          end: DateTime(today.year, today.month + 1),
        );

      case AnalyticsPeriod.yearly:
        return AnalyticsDateRange(
          period: period,
          start: DateTime(today.year),
          end: DateTime(today.year + 1),
        );
    }
  }

  bool contains(DateTime date) {
    return !date.isBefore(start) && date.isBefore(end);
  }

  // Chart labels according to the selected period.
  List<String> get labels {
    switch (period) {
      case AnalyticsPeriod.weekly:
        return const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

      case AnalyticsPeriod.monthly:
        final daysInMonth = DateTime(start.year, start.month + 1, 0).day;

        final count = (daysInMonth + 6) ~/ 7;

        return List.generate(count, (index) => 'W${index + 1}');

      case AnalyticsPeriod.yearly:
        return const [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec',
        ];
    }
  }

  int bucketIndex(DateTime date) {
    final local = date.toLocal();

    switch (period) {
      case AnalyticsPeriod.weekly:
        return local.weekday - 1;

      case AnalyticsPeriod.monthly:
        return (local.day - 1) ~/ 7;

      case AnalyticsPeriod.yearly:
        return local.month - 1;
    }
  }

  @override
  List<Object?> get props => [period, start, end];
}

// Individual bar chart data.
class AnalyticsChartItem extends Equatable {
  final String label;
  final int inflow;
  final int outflow;

  const AnalyticsChartItem({
    required this.label,
    required this.inflow,
    required this.outflow,
  });

  @override
  List<Object?> get props => [label, inflow, outflow];
}

// Complete analytics result.
class FinancialAnalyticsModel extends Equatable {
  final AnalyticsDateRange range;

  final int totalAdded;
  final int totalReceived;
  final int totalSent;
  final int transactionCount;

  final List<AnalyticsChartItem> chartItems;

  FinancialAnalyticsModel({
    required this.range,
    required this.totalAdded,
    required this.totalReceived,
    required this.totalSent,
    required this.transactionCount,
    required List<AnalyticsChartItem> chartItems,
  }) : chartItems = List.unmodifiable(chartItems);

  int get totalInflow => totalAdded + totalReceived;

  int get totalOutflow => totalSent;

  int get netInflow => totalInflow - totalOutflow;

  int get totalVolume => totalAdded + totalReceived + totalSent;

  bool get hasTransactions => transactionCount > 0;

  double get addedPercentage =>
      totalVolume == 0 ? 0.0 : totalAdded / totalVolume * 100;

  double get receivedPercentage =>
      totalVolume == 0 ? 0.0 : totalReceived / totalVolume * 100;

  double get sentPercentage =>
      totalVolume == 0 ? 0.0 : totalSent / totalVolume * 100;

  factory FinancialAnalyticsModel.fromTransactions({
    required AnalyticsDateRange range,
    required Iterable<TransactionModel> transactions,
  }) {
    int added = 0;
    int received = 0;
    int sent = 0;
    int count = 0;

    final labels = range.labels;

    final inflows = List<int>.filled(labels.length, 0);

    final outflows = List<int>.filled(labels.length, 0);

    final processedIds = <String>{};

    for (final transaction in transactions) {
      // Only completed transactions.
      if (!transaction.isCompleted) {
        continue;
      }

      if (!range.contains(transaction.createdAt)) {
        continue;
      }

      // Prevent duplicate counting.
      if (!processedIds.add(transaction.id)) {
        continue;
      }

      if (transaction.amount <= 0 || transaction.currency != 'PKR') {
        continue;
      }

      final index = range.bucketIndex(transaction.createdAt);

      if (index < 0 || index >= labels.length) {
        continue;
      }

      if (transaction.isTopUp && transaction.isCredit) {
        added += transaction.amount;

        inflows[index] += transaction.amount;
      } else if (!transaction.isTopUp && transaction.isCredit) {
        received += transaction.amount;

        inflows[index] += transaction.amount;
      } else if (!transaction.isTopUp && transaction.isDebit) {
        sent += transaction.amount;

        outflows[index] += transaction.amount;
      } else {
        continue;
      }

      count++;
    }

    final items = List.generate(
      labels.length,
      (index) => AnalyticsChartItem(
        label: labels[index],
        inflow: inflows[index],
        outflow: outflows[index],
      ),
    );

    return FinancialAnalyticsModel(
      range: range,
      totalAdded: added,
      totalReceived: received,
      totalSent: sent,
      transactionCount: count,
      chartItems: items,
    );
  }

  @override
  List<Object?> get props => [
    range,
    totalAdded,
    totalReceived,
    totalSent,
    transactionCount,
    chartItems,
  ];
}
