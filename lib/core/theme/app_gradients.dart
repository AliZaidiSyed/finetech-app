import 'package:finetech_app/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

class AppGradients {
  AppGradients._();

  static const LinearGradient primary = LinearGradient(
    colors: [AppColors.pink, AppColors.purple, AppColors.blue, AppColors.cyan],
  );
  static const LinearGradient balanceCard = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.purple, AppColors.pink, AppColors.blue],
  );

  static const LinearGradient background = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.background, AppColors.surface, AppColors.background],
  );

  static const RadialGradient auroraGlow = RadialGradient(
    colors: [Color(0x806635D9), Color(0x003475FF)],
  );
}
