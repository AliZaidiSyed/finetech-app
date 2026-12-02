import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class CustomBottomNav extends StatelessWidget {
  final int selectedIndex;
  final bool rail;

  final ValueChanged<int> onDestinationSelected;

  const CustomBottomNav({
    super.key,
    required this.selectedIndex,
    this.rail = false,
    required this.onDestinationSelected,
  });

  static const destinations = [
    NavigationDestination(
      icon: Icon(Icons.home_outlined, color: AppColors.textMuted),
      selectedIcon: Icon(Icons.home_rounded, color: AppColors.cyan),
      label: 'Home',
    ),

    NavigationDestination(
      icon: Icon(Icons.credit_card_outlined, color: AppColors.textMuted),
      selectedIcon: Icon(Icons.credit_card_rounded, color: AppColors.cyan),
      label: 'Cards',
    ),

    NavigationDestination(
      icon: Icon(Icons.history_outlined, color: AppColors.textMuted),
      selectedIcon: Icon(Icons.history_rounded, color: AppColors.cyan),
      label: 'History',
    ),

    NavigationDestination(
      icon: Icon(Icons.person_outline_rounded, color: AppColors.textMuted),
      selectedIcon: Icon(Icons.person_rounded, color: AppColors.cyan),
      label: 'Profile',
    ),

    NavigationDestination(
      icon: Icon(Icons.settings_outlined, color: AppColors.textMuted),
      selectedIcon: Icon(Icons.settings_rounded, color: AppColors.cyan),
      label: 'Settings',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(11) / 11;
    if (rail) {
      return SafeArea(
        child: NavigationRail(
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.cyan.withValues(alpha: 0.14),
          minWidth: 88,
          labelType: scale > 1.3
              ? NavigationRailLabelType.none
              : NavigationRailLabelType.all,
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
          destinations: destinations
              .map(
                (destination) => NavigationRailDestination(
                  icon: destination.icon,
                  selectedIcon: destination.selectedIcon,
                  label: Text(destination.label),
                ),
              )
              .toList(),
        ),
      );
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.glassBorder)),
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
            final selected = states.contains(WidgetState.selected);

            return TextStyle(
              color: selected ? AppColors.cyan : AppColors.textSecondary,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            );
          }),
        ),
        child: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          height: 72,
          indicatorColor: AppColors.cyan.withValues(alpha: 0.14),
          animationDuration: const Duration(milliseconds: 250),
          labelBehavior: MediaQuery.sizeOf(context).width < 360 || scale > 1.3
              ? NavigationDestinationLabelBehavior.alwaysHide
              : NavigationDestinationLabelBehavior.alwaysShow,

          destinations: destinations,
        ),
      ),
    );
  }
}
