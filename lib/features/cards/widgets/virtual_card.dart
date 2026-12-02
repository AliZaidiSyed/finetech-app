import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

import '../models/card_model.dart';

class VirtualCard extends StatelessWidget {
  final CardModel card;

  final bool showDetails;

  const VirtualCard({super.key, required this.card, this.showDetails = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 215),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: card.isFrozen || card.isExpired
              ? const [
                  AppColors.surface,
                  AppColors.surfaceLight,
                  AppColors.background,
                ]
              : const [Color(0xFF222044), Color(0xFF6635D9), Color(0xFF164D81)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.glassBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue.withValues(alpha: 0.15),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -65,
            top: -80,
            child: _decorativeCircle(size: 240, opacity: 0.12),
          ),

          Positioned(
            right: -95,
            top: -110,
            child: _decorativeCircle(size: 300, opacity: 0.08),
          ),

          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Paymate',

                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    Text(
                      'VIRTUAL CARD',

                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                Row(
                  children: [
                    _buildChip(),

                    const Spacer(),

                    if (card.isFrozen)
                      const Icon(
                        Icons.ac_unit_rounded,

                        color: AppColors.white,
                        size: 24,
                      )
                    else if (card.isExpired)
                      const Icon(
                        Icons.event_busy_rounded,

                        color: AppColors.white,
                        size: 24,
                      )
                    else
                      const Icon(
                        Icons.contactless_outlined,

                        color: AppColors.white,
                        size: 28,
                      ),
                  ],
                ),

                const SizedBox(height: 20),

                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    showDetails
                        ? card.demoCardReference
                        : card.maskedCardNumber,

                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2,
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CARDHOLDER',

                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                              letterSpacing: 1,
                            ),
                          ),

                          const SizedBox(height: 6),

                          Text(
                            card.displayCardholderName,

                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 16),

                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'VALID THRU',

                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 10,
                          ),
                        ),

                        const SizedBox(height: 6),

                        Text(
                          card.expiryDate,

                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _decorativeCircle({required double size, required double opacity}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.pink.withValues(alpha: opacity),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.10)),
      ),
    );
  }

  Widget _buildChip() {
    return Container(
      width: 43,
      height: 32,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF0E4C0), Color(0xFFC2AA76)],
        ),
        borderRadius: BorderRadius.circular(7),
      ),
      child: const Icon(
        Icons.memory_rounded,

        color: Color(0xFF8B7854),
        size: 24,
      ),
    );
  }
}
