import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../cubit/card_cubit.dart';
import '../cubit/card_state.dart';

import '../models/card_model.dart';

import '../widgets/virtual_card.dart';

class CardDetailsScreen extends StatefulWidget {
  final String userId;

  const CardDetailsScreen({super.key, required this.userId});

  @override
  State<CardDetailsScreen> createState() => _CardDetailsScreenState();
}

class _CardDetailsScreenState extends State<CardDetailsScreen> {
  bool _showDetails = false;

  void _toggleDetails() {
    final cubit = context.read<CardCubit>();

    if (!cubit.ownsSession(widget.userId) ||
        !cubit.state.hasCard ||
        cubit.state.isBusy) {
      return;
    }

    setState(() {
      _showDetails = !_showDetails;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Card Details'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: Center(
          child: SizedBox(
            width: 720,
            height: double.infinity,
            child: SafeArea(
              child: BlocConsumer<CardCubit, CardState>(
                listener: (context, state) {
                  if (state.card == null || state.isBusy) {
                    if (_showDetails) {
                      setState(() {
                        _showDetails = false;
                      });
                    }
                  }
                },
                builder: (context, state) {
                  final cubit = context.read<CardCubit>();

                  final card = state.card;

                  if (state.isBusy && cubit.ownsSession(widget.userId)) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppColors.cyan),
                    );
                  }

                  if (!cubit.ownsSession(widget.userId) ||
                      card == null ||
                      state.status != CardStatus.success) {
                    return _buildUnavailableState();
                  }

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                    children: [
                      VirtualCard(card: card, showDetails: _showDetails),

                      const SizedBox(height: 20),

                      OutlinedButton.icon(
                        onPressed: _toggleDetails,
                        icon: Icon(
                          _showDetails
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        label: Text(
                          _showDetails ? 'Hide Details' : 'Show Details',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.cyan,
                          side: const BorderSide(color: AppColors.cyan),
                          minimumSize: const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),

                      const SizedBox(height: 26),

                      _buildCardInformation(card),

                      const SizedBox(height: 20),

                      _buildUsageInformation(),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardInformation(CardModel card) {
    final createdDate = DateFormat(
      'dd MMM yyyy',
      'en_US',
    ).format(card.createdAt.toLocal());

    final statusColor = card.isExpired
        ? AppColors.error
        : card.isFrozen
        ? AppColors.warning
        : AppColors.success;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Card Information',

            style: TextStyle(
              color: AppColors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 18),

          _detailRow(label: 'Cardholder', value: card.displayCardholderName),

          _detailRow(label: 'Card Type', value: 'Virtual  Card'),

          _detailRow(
            label: 'Card Reference',
            value: _showDetails
                ? card.demoCardReference
                : card.maskedCardNumber,
          ),

          _detailRow(label: 'Expiry Date', value: card.expiryDate),

          _detailRow(label: 'Issued On', value: createdDate),

          _detailRow(
            label: 'Card Status',
            value: card.status,
            valueColor: statusColor,
            showDivider: false,
          ),
        ],
      ),
    );
  }

  Widget _detailRow({
    required String label,
    required String value,
    Color valueColor = AppColors.white,
    bool showDivider = true,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  label,

                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Text(
                  value,

                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: valueColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),

        if (showDivider) const Divider(color: AppColors.glassBorder, height: 1),
      ],
    );
  }

  Widget _buildUsageInformation() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: AppColors.cyan),

              SizedBox(width: 10),

              Expanded(
                child: Text(
                  'Card Security',

                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          SizedBox(height: 14),

          Text(
            'Your card is associated with your '
            'authenticated account.',

            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnavailableState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.lock_outline_rounded,

              color: AppColors.warning,
              size: 48,
            ),

            const SizedBox(height: 18),

            const Text(
              'Card details are unavailable.',

              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.white,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 10),

            const Text(
              'Please return to the card screen.',

              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),

            const SizedBox(height: 16),

            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text(
                'Go Back',

                style: TextStyle(color: AppColors.cyan),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
