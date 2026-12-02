import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

class OnboardingPage extends StatelessWidget {
  final IconData icon;

  final String title;

  final String description;

  final List<String> features;

  const OnboardingPage({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.features,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildIllustration(),

                  const SizedBox(height: 30),

                  Text(
                    title,

                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      height: 1.2,
                    ),
                  ),

                  const SizedBox(height: 16),

                  Text(
                    description,

                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                      height: 1.7,
                    ),
                  ),

                  const SizedBox(height: 26),

                  _buildFeatureCard(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildIllustration() {
    return SizedBox(
      width: 220,
      height: 220,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 220,
            height: 220,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppGradients.auroraGlow,
            ),
          ),

          Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.glass,
              border: Border.all(color: AppColors.glassBorder),
            ),
          ),

          Container(
            width: 140,
            height: 140,
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(
              gradient: AppGradients.primary,
              shape: BoxShape.circle,
            ),
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surfaceLight,
              ),
              child: Icon(icon, color: AppColors.cyan, size: 68),
            ),
          ),

          Positioned(
            top: 25,
            right: 30,
            child: _buildDecorationDot(AppColors.pink, 10),
          ),

          Positioned(
            bottom: 35,
            left: 25,
            child: _buildDecorationDot(AppColors.cyan, 8),
          ),

          Positioned(
            bottom: 18,
            right: 52,
            child: _buildDecorationDot(AppColors.blue, 6),
          ),
        ],
      ),
    );
  }

  Widget _buildDecorationDot(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.40), blurRadius: 12),
        ],
      ),
    );
  }

  Widget _buildFeatureCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        children: [
          for (int i = 0; i < features.length; i++) ...[
            Row(
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,

                  color: AppColors.success,
                  size: 20,
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Text(
                    features[i],

                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),

            if (i != features.length - 1) const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}
