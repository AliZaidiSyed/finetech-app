import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/injection.dart';

import '../../settings/cubit/settings_cubit.dart';
import '../../settings/cubit/settings_state.dart';

import '../cubit/financial_analytics_cubit.dart';
import '../cubit/financial_analytics_state.dart';

import '../models/financial_analytics_model.dart';

import '../widgets/analytics_summary_card.dart';
import '../widgets/analytics_period_filter.dart';
import '../widgets/inflow_outflow_chart.dart';
import '../widgets/transaction_breakdown_chart.dart';

class FinancialAnalyticsScreen extends StatelessWidget {
  final String userId;

  const FinancialAnalyticsScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey(userId),

      create: (_) => getIt<FinancialAnalyticsCubit>()..load(userId),

      child: BlocProvider<SettingsCubit>(
        create: (_) => getIt<SettingsCubit>()..loadPreferences(userId),
        child: _FinancialAnalyticsView(userId: userId),
      ),
    );
  }
}

class _FinancialAnalyticsView extends StatelessWidget {
  final String userId;

  const _FinancialAnalyticsView({required this.userId});

  String _dateLabel(AnalyticsDateRange range) {
    const months = [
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

    final start = range.start;

    final lastDay = DateTime(
      range.end.year,
      range.end.month,
      range.end.day - 1,
    );

    switch (range.period) {
      case AnalyticsPeriod.weekly:
        return '${start.day} ${months[start.month - 1]} '
            '${start.year} - '
            '${lastDay.day} ${months[lastDay.month - 1]} '
            '${lastDay.year}';

      case AnalyticsPeriod.monthly:
        return '${months[start.month - 1]} ${start.year}';

      case AnalyticsPeriod.yearly:
        return '${start.year}';
    }
  }

  Widget _summaryCards(
    FinancialAnalyticsModel analytics, {
    required bool hidden,
  }) {
    final cards = [
      AnalyticsSummaryCard(
        hidden: hidden,
        title: 'Money Added',

        amount: analytics.totalAdded,

        icon: Icons.account_balance_wallet_outlined,

        color: analyticsCyan,
      ),

      AnalyticsSummaryCard(
        hidden: hidden,
        title: 'Money Received',

        amount: analytics.totalReceived,

        icon: Icons.south_west_rounded,

        color: analyticsGreen,
      ),

      AnalyticsSummaryCard(
        hidden: hidden,
        title: 'Money Sent',

        amount: analytics.totalSent,

        icon: Icons.north_east_rounded,

        color: analyticsRed,
      ),

      AnalyticsSummaryCard(
        hidden: hidden,
        title: 'Net Inflow',

        amount: analytics.netInflow,

        icon: Icons.insights_rounded,

        color: analytics.netInflow < 0 ? analyticsRed : analyticsPurple,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;

        final columns = constraints.maxWidth < 300 || largeText ? 1 : 2;

        final width = columns == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - 12) / 2;

        return Wrap(
          spacing: 12,

          runSpacing: 12,

          children: cards.map((card) {
            return SizedBox(width: width, child: card);
          }).toList(),
        );
      },
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String description,
    VoidCallback? onRetry,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),

      decoration: BoxDecoration(
        color: analyticsSurface,

        borderRadius: BorderRadius.circular(22),
      ),

      child: Column(
        children: [
          Icon(icon, size: 46, color: analyticsCyan),

          const SizedBox(height: 16),

          Text(
            title,

            textAlign: TextAlign.center,

            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            description,

            textAlign: TextAlign.center,

            style: const TextStyle(color: analyticsMuted, fontSize: 13),
          ),

          if (onRetry != null) ...[
            const SizedBox(height: 16),

            OutlinedButton.icon(
              onPressed: onRetry,

              icon: const Icon(Icons.refresh_rounded),

              label: const Text('Retry'),

              style: OutlinedButton.styleFrom(
                foregroundColor: analyticsCyan,

                side: const BorderSide(color: analyticsCyan),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1030),

      appBar: AppBar(
        title: const Text(
          'Financial Analytics',

          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),

        foregroundColor: Colors.white,

        backgroundColor: const Color(0xFF0D1030),

        elevation: 0,

        actions: [
          BlocBuilder<FinancialAnalyticsCubit, FinancialAnalyticsState>(
            builder: (context, state) {
              final cubit = context.read<FinancialAnalyticsCubit>();

              return IconButton(
                tooltip: 'Refresh',

                onPressed: state.isLoading || !cubit.ownsSession(userId)
                    ? null
                    : () => cubit.refresh(),

                icon: const Icon(Icons.refresh_rounded),
              );
            },
          ),

          const SizedBox(width: 8),
        ],
      ),

      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,

            end: Alignment.bottomRight,

            colors: [Color(0xFF0D1030), Color(0xFF181442), Color(0xFF21153F)],
          ),
        ),

        child: SafeArea(
          top: false,

          child: BlocBuilder<FinancialAnalyticsCubit, FinancialAnalyticsState>(
            builder: (context, state) {
              final cubit = context.read<FinancialAnalyticsCubit>();

              final activeSession = cubit.ownsSession(userId);

              return RefreshIndicator(
                color: analyticsCyan,

                backgroundColor: analyticsSurface,

                onRefresh: cubit.refresh,

                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),

                  padding: const EdgeInsets.all(18),

                  children: [
                    AnalyticsPeriodFilter(
                      selected: state.period,

                      onChanged: (period) {
                        if (cubit.ownsSession(userId)) {
                          cubit.selectPeriod(period);
                        }
                      },
                    ),

                    const SizedBox(height: 20),

                    if (!activeSession) ...[
                      _message(
                        icon: Icons.lock_outline_rounded,

                        title: 'Session unavailable',

                        description: 'Please login again.',
                      ),
                    ] else if (state.isLoading || state.isInitial) ...[
                      const SizedBox(height: 110),

                      const Center(
                        child: CircularProgressIndicator(color: analyticsCyan),
                      ),
                    ] else if (state.isFailure) ...[
                      _message(
                        icon: Icons.cloud_off_outlined,

                        title: 'Unable to load analytics',

                        description: state.errorMessage ?? 'Please try again.',

                        onRetry: () => cubit.refresh(),
                      ),
                    ] else if (state.analytics != null) ...[
                      Text(
                        _dateLabel(state.analytics!.range),

                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 6),

                      const Text(
                        'Virtual funds only',

                        style: TextStyle(color: analyticsMuted, fontSize: 12),
                      ),

                      const SizedBox(height: 18),

                      BlocBuilder<SettingsCubit, SettingsState>(
                        builder: (context, settingsState) {
                          final settingsCubit = context.read<SettingsCubit>();
                          final preferenceAvailable =
                              cubit.ownsSession(userId) &&
                              settingsCubit.ownsSession(userId) &&
                              settingsState.hasPreferences &&
                              !settingsState.isBusy &&
                              settingsState.errorMessage == null;

                          // Keep amounts hidden until the preference is loaded.
                          final hidden =
                              !preferenceAvailable ||
                              settingsState.hideBalance != false;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _summaryCards(state.analytics!, hidden: hidden),
                              const SizedBox(height: 20),
                              if (hidden) ...[
                                _message(
                                  icon: Icons.visibility_off_outlined,
                                  title: 'Financial information hidden',
                                  description: settingsState.isLoading
                                      ? 'Loading your privacy preference...'
                                      : !preferenceAvailable
                                      ? 'Your privacy preference is unavailable.'
                                      : 'Turn off Hide Balance by Default '
                                            'in Settings to view financial analytics.',
                                  onRetry:
                                      !preferenceAvailable &&
                                          !settingsState.isBusy &&
                                          cubit.ownsSession(userId)
                                      ? () => settingsCubit.loadPreferences(
                                          userId,
                                        )
                                      : null,
                                ),
                              ] else if (!state.hasTransactions) ...[
                                _message(
                                  icon: Icons.bar_chart_rounded,
                                  title: 'No transactions yet',
                                  description:
                                      'Your financial activity will '
                                      'appear here for this period.',
                                ),
                              ] else ...[
                                InflowOutflowChart(items: state.chartItems),
                                const SizedBox(height: 20),
                                TransactionBreakdownChart(
                                  analytics: state.analytics!,
                                ),
                              ],
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 24),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
