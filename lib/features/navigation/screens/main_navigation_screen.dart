import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';

import '../../../shared/widgets/custom_bottom_nav.dart';

import '../../dashboard/screens/dashboard_screen.dart';
import '../../cards/screens/cards_screen.dart';
import '../../transactions/screens/transaction_history_screen.dart';
import '../../profile/screens/profile_screen.dart';
import '../../settings/screens/settings_screen.dart';

import '../cubit/navigation_cubit.dart';
import '../cubit/navigation_state.dart';

class MainNavigationScreen extends StatelessWidget {
  final String userId;

  const MainNavigationScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<NavigationCubit>(
      key: ValueKey(userId),
      create: (_) => getIt<NavigationCubit>(),
      child: MainNavigationView(userId: userId),
    );
  }
}

class MainNavigationView extends StatelessWidget {
  final String userId;

  const MainNavigationView({super.key, required this.userId});

  Widget _buildScreen(NavigationTab tab) {
    switch (tab) {
      case NavigationTab.home:
        return const DashboardScreen();

      case NavigationTab.cards:
        return CardsScreen(userId: userId);

      case NavigationTab.history:
        return TransactionHistoryScreen(userId: userId);

      case NavigationTab.profile:
        return ProfileScreen(userId: userId);

      case NavigationTab.settings:
        return SettingsScreen(userId: userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NavigationCubit, NavigationState>(
      builder: (context, state) {
        final cubit = context.read<NavigationCubit>();

        final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;

        final size = MediaQuery.sizeOf(context);
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final useRail =
            !keyboardVisible && size.width >= 720 && size.height >= 520 * scale;

        void selectDestination(int index) {
          FocusManager.instance.primaryFocus?.unfocus();
          cubit.changeIndex(index);
        }

        return PopScope<Object?>(
          canPop: state.isHome,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;

            if (!cubit.state.isHome) {
              cubit.goHome();
            }
          },
          child: Scaffold(
            backgroundColor: AppColors.background,
            body: Row(
              children: [
                SizedBox(
                  width: useRail
                      ? 88 + MediaQuery.paddingOf(context).horizontal
                      : 0,
                  child: useRail
                      ? CustomBottomNav(
                          rail: true,
                          selectedIndex: state.selectedIndex,
                          onDestinationSelected: selectDestination,
                        )
                      : null,
                ),
                Expanded(
                  child: KeyedSubtree(
                    key: ValueKey(state.selectedTab),
                    child: _buildScreen(state.selectedTab),
                  ),
                ),
              ],
            ),
            bottomNavigationBar: keyboardVisible || useRail
                ? null
                : CustomBottomNav(
                    selectedIndex: state.selectedIndex,
                    onDestinationSelected: selectDestination,
                  ),
          ),
        );
      },
    );
  }
}
