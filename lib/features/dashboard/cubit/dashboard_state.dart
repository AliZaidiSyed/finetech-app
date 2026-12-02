import 'package:equatable/equatable.dart';
import 'package:finetech_app/features/dashboard/models/dashboard_data.dart';

enum DashboardStatus { initial, loading, success, failure }

class DashboardState extends Equatable {
  final DashboardStatus status;
  final DashboardData? data;
  final bool isBalanceVisible;
  final String? errorMessage;

  const DashboardState({
    this.status = DashboardStatus.initial,
    this.data,
    this.isBalanceVisible = true,
    this.errorMessage,
  });

  DashboardState copyWith({
    DashboardStatus? status,
    DashboardData? data,
    bool? isBalanceVisible,
    String? errorMessage,
  }) {
    return DashboardState(
      status: status ?? this.status,
      data: data ?? this.data,
      isBalanceVisible: isBalanceVisible ?? this.isBalanceVisible,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, data, isBalanceVisible, errorMessage];
}
