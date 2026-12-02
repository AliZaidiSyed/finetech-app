import 'package:equatable/equatable.dart';

enum OnboardingStatus {
  initial,
  loading,
  welcome,
  saving,
  completed,
  loadFailure,
}

class OnboardingState extends Equatable {
  static const int pageCount = 3;

  final OnboardingStatus status;

  final int currentPage;

  final String? errorMessage;

  const OnboardingState({
    this.status = OnboardingStatus.initial,
    this.currentPage = 0,
    this.errorMessage,
  });

  bool get isLoading => status == OnboardingStatus.loading;

  bool get isSaving => status == OnboardingStatus.saving;

  bool get isCompleted => status == OnboardingStatus.completed;

  bool get isFirstPage => currentPage == 0;

  bool get isLastPage => currentPage == pageCount - 1;

  OnboardingState copyWith({
    OnboardingStatus? status,
    int? currentPage,
    String? errorMessage,
  }) {
    return OnboardingState(
      status: status ?? this.status,
      currentPage: currentPage ?? this.currentPage,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, currentPage, errorMessage];
}
