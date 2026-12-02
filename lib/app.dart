import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/di/injection.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_colors.dart';

import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/bloc/auth_state.dart';
import 'features/auth/screens/login_screen.dart';

import 'features/navigation/screens/main_navigation_screen.dart';

import 'features/onboarding/cubit/onboarding_cubit.dart';
import 'features/onboarding/cubit/onboarding_state.dart';
import 'features/onboarding/screens/onboarding_screen.dart';

class FineTechApp extends StatelessWidget {
  const FineTechApp({super.key});

  static String _sessionKey(AuthState state) {
    final uid = state.user?.uid;

    if (state.status == AuthStatus.authenticated &&
        uid != null &&
        uid.isNotEmpty) {
      return 'authenticated:$uid';
    }

    return 'unauthenticated';
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(create: (_) => getIt<AuthBloc>()),

        BlocProvider<OnboardingCubit>(
          create: (_) => getIt<OnboardingCubit>()..checkOnboarding(),
        ),
      ],
      child: BlocBuilder<AuthBloc, AuthState>(
        buildWhen: (previous, current) =>
            _sessionKey(previous) != _sessionKey(current),

        builder: (context, state) {
          return MaterialApp(
            key: ValueKey<String>(_sessionKey(state)),
            title: 'Paymate',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.darkTheme,
            home: const AuthGate(),
          );
        },
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OnboardingCubit, OnboardingState>(
      builder: (context, onboardingState) {
        return BlocBuilder<AuthBloc, AuthState>(
          builder: (context, authState) {
            if (authState.status == AuthStatus.initial ||
                onboardingState.status == OnboardingStatus.initial ||
                onboardingState.isLoading) {
              return const _StartupLoadingScreen();
            }

            if (onboardingState.status == OnboardingStatus.loadFailure) {
              return _StartupErrorScreen(
                message:
                    onboardingState.errorMessage ??
                    'Unable to initialize Paymate.',

                onRetry: () {
                  context.read<OnboardingCubit>().checkOnboarding();
                },
              );
            }

            if (!onboardingState.isCompleted) {
              return const OnboardingScreen();
            }

            final uid = authState.user?.uid;

            if (authState.status == AuthStatus.authenticated &&
                uid != null &&
                uid.isNotEmpty) {
              return MainNavigationScreen(key: ValueKey(uid), userId: uid);
            }

            return const LoginScreen();
          },
        );
      },
    );
  }
}

class _StartupLoadingScreen extends StatelessWidget {
  const _StartupLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.account_balance_wallet_rounded,

              color: AppColors.cyan,
              size: 58,
            ),

            SizedBox(height: 18),

            Text(
              'Paymate',

              style: TextStyle(
                color: AppColors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),

            SizedBox(height: 28),

            CircularProgressIndicator(color: AppColors.cyan),
          ],
        ),
      ),
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  final String message;

  final VoidCallback onRetry;

  const _StartupErrorScreen({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,

                  color: AppColors.warning,
                  size: 52,
                ),

                const SizedBox(height: 20),

                const Text(
                  'Unable to Start Paymate',

                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  message,

                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 20),

                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Try Again'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.cyan),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
