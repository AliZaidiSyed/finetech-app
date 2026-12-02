import 'package:flutter_bloc/flutter_bloc.dart';

import '../repository/onboarding_repository.dart';
import 'onboarding_state.dart';

class OnboardingCubit extends Cubit<OnboardingState> {
  final OnboardingRepository _repository;

  OnboardingCubit(this._repository) : super(const OnboardingState());

  Future<void> checkOnboarding() async {
    if (isClosed ||
        state.isLoading ||
        state.isSaving ||
        state.isCompleted ||
        state.status == OnboardingStatus.welcome) {
      return;
    }

    emit(const OnboardingState(status: OnboardingStatus.loading));

    try {
      final completed = await _repository.isOnboardingCompleted();

      if (isClosed) return;

      emit(
        OnboardingState(
          status: completed
              ? OnboardingStatus.completed
              : OnboardingStatus.welcome,
        ),
      );
    } catch (_) {
      if (isClosed) return;

      emit(
        const OnboardingState(
          status: OnboardingStatus.loadFailure,

          errorMessage:
              'Unable to load application preferences. '
              'Please try again.',
        ),
      );
    }
  }

  void changePage(int index) {
    if (isClosed || state.status != OnboardingStatus.welcome) {
      return;
    }

    if (index < 0 ||
        index >= OnboardingState.pageCount ||
        index == state.currentPage) {
      return;
    }

    emit(state.copyWith(currentPage: index));
  }

  Future<void> completeOnboarding() async {
    if (isClosed || state.status != OnboardingStatus.welcome) {
      return;
    }

    emit(state.copyWith(status: OnboardingStatus.saving));

    try {
      await _repository.completeOnboarding();

      if (isClosed) return;

      emit(state.copyWith(status: OnboardingStatus.completed));
    } catch (_) {
      if (isClosed) return;

      emit(
        state.copyWith(
          status: OnboardingStatus.welcome,

          errorMessage:
              'Unable to save onboarding progress. '
              'Please try again.',
        ),
      );
    }
  }
}
