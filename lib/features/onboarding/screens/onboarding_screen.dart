import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../cubit/onboarding_cubit.dart';
import '../cubit/onboarding_state.dart';

import '../widgets/onboarding_page.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final PageController _pageController;

  bool _movingPage = false;

  static const List<OnboardingPage> _pages = [
    OnboardingPage(
      icon: Icons.account_balance_wallet_rounded,
      title: 'Welcome to Paymate',

      description:
          'Experience digital banking with a simple, '
          'modern and easy-to-use interface.',

      features: [
        'Manage your digital wallet',
        'Create your virtual debit card',
      ],
    ),

    OnboardingPage(
      icon: Icons.swap_horiz_rounded,
      title: 'Manage Your Money',

      description:
          'Explore money transfers, QR payments '
          'and currency conversion in one application.',

      features: [
        'Send virtual funds and scan QR codes',
        'View transactions and PDF receipts',
      ],
    ),

    OnboardingPage(
      icon: Icons.verified_user_outlined,
      title: 'Stay in Control',

      description:
          'Manage your transaction PIN, virtual card '
          'and personal account preferences.',

      features: [
        'Transaction PIN management and recovery',
        'Freeze or unfreeze your virtual card',
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();

    _pageController = PageController(
      initialPage: context.read<OnboardingCubit>().state.currentPage,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();

    super.dispose();
  }

  Future<void> _goToPage(int index) async {
    final cubit = context.read<OnboardingCubit>();

    if (_movingPage ||
        cubit.state.isSaving ||
        !_pageController.hasClients ||
        index < 0 ||
        index >= _pages.length) {
      return;
    }

    _movingPage = true;

    try {
      await _pageController.animateToPage(
        index,

        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } finally {
      _movingPage = false;
    }
  }

  Future<void> _continue() async {
    final cubit = context.read<OnboardingCubit>();

    final state = cubit.state;

    if (state.isSaving || _movingPage) return;

    if (state.isLastPage) {
      await cubit.completeOnboarding();
    } else {
      await _goToPage(state.currentPage + 1);
    }
  }

  Future<void> _skipOnboarding() async {
    final cubit = context.read<OnboardingCubit>();

    if (cubit.state.isSaving) return;

    await cubit.completeOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OnboardingCubit, OnboardingState>(
      builder: (context, state) {
        return Scaffold(
          backgroundColor: AppColors.background,
          body: Container(
            decoration: const BoxDecoration(gradient: AppGradients.background),
            child: Center(
              child: SizedBox(
                width: 720,
                height: double.infinity,
                child: SafeArea(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final scale =
                          MediaQuery.textScalerOf(context).scale(14) / 14;
                      final minHeight = 600.0 * (scale < 1 ? 1.0 : scale);
                      final height = constraints.maxHeight < minHeight
                          ? minHeight
                          : constraints.maxHeight;
                      return SingleChildScrollView(
                        primary: false,
                        physics: height > constraints.maxHeight
                            ? const ClampingScrollPhysics()
                            : const NeverScrollableScrollPhysics(),
                        child: SizedBox(
                          width: constraints.maxWidth,
                          height: height,
                          child: Column(
                            children: [
                              _buildHeader(state),

                              Expanded(
                                child: PageView(
                                  controller: _pageController,
                                  physics: state.isSaving
                                      ? const NeverScrollableScrollPhysics()
                                      : const PageScrollPhysics(),

                                  onPageChanged: (index) {
                                    context.read<OnboardingCubit>().changePage(
                                      index,
                                    );
                                  },
                                  children: _pages,
                                ),
                              ),

                              const SizedBox(height: 12),

                              _buildPageIndicator(state),

                              if (state.errorMessage != null)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    12,
                                    20,
                                    0,
                                  ),
                                  child: Text(
                                    state.errorMessage!,

                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AppColors.error,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),

                              _buildBottomControls(state),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(OnboardingState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 16, 4),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.account_balance_wallet_rounded,

              color: AppColors.cyan,
              size: 23,
            ),
          ),

          const SizedBox(width: 10),

          const Expanded(
            child: Text(
              'Paymate',

              style: TextStyle(
                color: AppColors.white,
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          TextButton(
            onPressed: state.isSaving ? null : _skipOnboarding,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
            ),
            child: const Text('Skip'),
          ),
        ],
      ),
    );
  }

  Widget _buildPageIndicator(OnboardingState state) {
    return Semantics(
      label:
          'Page ${state.currentPage + 1} '
          'of ${_pages.length}',

      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(_pages.length, (index) {
          final selected = index == state.currentPage;

          return AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: selected ? 24 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.cyan
                  : AppColors.textMuted.withValues(alpha: 0.35),

              borderRadius: BorderRadius.circular(10),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildBottomControls(OnboardingState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        children: [
          Row(
            children: [
              if (!state.isFirstPage) ...[
                OutlinedButton(
                  onPressed: state.isSaving
                      ? null
                      : () => _goToPage(state.currentPage - 1),

                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.cyan,
                    minimumSize: const Size(80, 54),
                    side: const BorderSide(color: AppColors.glassBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text('Back'),
                ),

                const SizedBox(width: 12),
              ],

              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: AppGradients.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ElevatedButton(
                    onPressed: state.isSaving ? null : _continue,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: AppColors.white,
                      shadowColor: Colors.transparent,
                      disabledBackgroundColor: AppColors.surfaceLight,
                      disabledForegroundColor: AppColors.textSecondary,
                      minimumSize: const Size(double.infinity, 54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (state.isSaving) ...[
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          ),

                          const SizedBox(width: 10),
                        ],

                        Flexible(
                          child: Text(
                            state.isSaving
                                ? 'Saving...'
                                : state.isLastPage
                                ? 'Get Started'
                                : 'Next',

                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                        if (!state.isSaving) ...[
                          const SizedBox(width: 10),

                          const Icon(Icons.arrow_forward_rounded, size: 20),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
