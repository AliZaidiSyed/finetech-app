class OnboardingRepository {
  bool _completed = false;

  Future<bool> isOnboardingCompleted() async => _completed;

  Future<void> completeOnboarding() async {
    _completed = true;
  }
}
