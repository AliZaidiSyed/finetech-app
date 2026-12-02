import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class CustomAppBar extends AppBar {
  CustomAppBar({super.key, required String heading, super.actions})
    : super(
        title: Text(heading),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
      );
}
