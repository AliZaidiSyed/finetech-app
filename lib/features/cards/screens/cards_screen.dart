import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../cubit/card_cubit.dart';
import '../cubit/card_state.dart';

import '../models/card_model.dart';

import '../widgets/virtual_card.dart';

import 'card_details_screen.dart';

class CardsScreen extends StatelessWidget {
  final String userId;

  const CardsScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CardCubit>(
      key: ValueKey(userId),
      create: (_) => getIt<CardCubit>()..loadCard(userId),
      child: CardsView(userId: userId),
    );
  }
}

class CardsView extends StatefulWidget {
  final String userId;

  const CardsView({super.key, required this.userId});

  @override
  State<CardsView> createState() => _CardsViewState();
}

class _CardsViewState extends State<CardsView> {
  bool _showDetails = false;

  bool _openingDetails = false;

  bool _confirmingStatus = false;

  Future<void> _refreshCard() async {
    final cubit = context.read<CardCubit>();

    if (cubit.state.isBusy || _openingDetails || _confirmingStatus) {
      return;
    }

    setState(() {
      _showDetails = false;
    });

    await cubit.loadCard(widget.userId);
  }

  Future<void> _createCard() async {
    final cubit = context.read<CardCubit>();

    if (!cubit.ownsSession(widget.userId) || !cubit.state.canCreateCard) {
      return;
    }

    await cubit.createCard();
  }

  void _toggleDetails() {
    final cubit = context.read<CardCubit>();

    if (!cubit.ownsSession(widget.userId) ||
        !cubit.state.hasCard ||
        cubit.state.isBusy ||
        _openingDetails ||
        _confirmingStatus) {
      return;
    }

    setState(() {
      _showDetails = !_showDetails;
    });
  }

  Future<void> _openCardDetails() async {
    if (_openingDetails || _confirmingStatus) {
      return;
    }

    final cubit = context.read<CardCubit>();

    if (!cubit.ownsSession(widget.userId) ||
        !cubit.state.hasCard ||
        cubit.state.isBusy) {
      return;
    }

    setState(() {
      _openingDetails = true;
      _showDetails = false;
    });

    try {
      await Navigator.push<void>(
        context,

        MaterialPageRoute<void>(
          builder: (_) => BlocProvider<CardCubit>.value(
            value: cubit,
            child: CardDetailsScreen(userId: widget.userId),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _openingDetails = false;
          _showDetails = false;
        });
      }
    }
  }

  Future<void> _confirmCardStatus() async {
    if (_confirmingStatus || _openingDetails) {
      return;
    }

    final cubit = context.read<CardCubit>();

    final card = cubit.state.card;

    if (!cubit.ownsSession(widget.userId) ||
        cubit.state.isBusy ||
        card == null ||
        card.isExpired) {
      return;
    }

    final shouldFreeze = !card.isFrozen;

    if (shouldFreeze && !cubit.state.canFreezeCard) {
      return;
    }

    if (!shouldFreeze && !cubit.state.canUnfreezeCard) {
      return;
    }

    setState(() {
      _confirmingStatus = true;
      _showDetails = false;
    });

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: AppColors.glassBorder),
            ),
            icon: Icon(
              shouldFreeze ? Icons.ac_unit_rounded : Icons.lock_open_rounded,

              color: shouldFreeze ? AppColors.cyan : AppColors.success,
              size: 42,
            ),
            title: Text(
              shouldFreeze ? 'Freeze Virtual Card?' : 'Unfreeze Virtual Card?',

              style: const TextStyle(
                color: AppColors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Text(
              shouldFreeze
                  ? 'Your virtual card will be marked '
                        'as frozen until you unfreeze it. '
                        'Your account balance and transfers '
                        'will remain unaffected.'
                  : 'Your virtual card will be '
                        'marked as active again.',

              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.6,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const Text(
                  'Cancel',

                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),

              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: shouldFreeze
                      ? AppColors.cyan
                      : AppColors.success,

                  foregroundColor: AppColors.background,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(shouldFreeze ? 'Freeze Card' : 'Unfreeze Card'),
              ),
            ],
          );
        },
      );

      if (!mounted || confirmed != true) {
        return;
      }

      if (!cubit.ownsSession(widget.userId) ||
          cubit.state.isBusy ||
          cubit.state.card != card) {
        return;
      }

      if (shouldFreeze) {
        if (!cubit.state.canFreezeCard) return;

        await cubit.freezeCard();
      } else {
        if (!cubit.state.canUnfreezeCard) return;

        await cubit.unfreezeCard();
      }

      if (!mounted || !cubit.ownsSession(widget.userId)) {
        return;
      }

      final updatedCard = cubit.state.card;

      if (cubit.state.status == CardStatus.success &&
          updatedCard != null &&
          updatedCard.isFrozen == shouldFreeze) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              backgroundColor: AppColors.surfaceLight,
              content: Text(
                shouldFreeze
                    ? 'Virtual card frozen successfully.'
                    : 'Virtual card unfrozen successfully.',

                style: const TextStyle(color: AppColors.white),
              ),
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() {
          _confirmingStatus = false;
          _showDetails = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Virtual Cards'),
        foregroundColor: AppColors.white,
        backgroundColor: AppColors.background,
        elevation: 0,
        actions: [
          BlocBuilder<CardCubit, CardState>(
            builder: (context, state) {
              return IconButton(
                tooltip: 'Refresh card',
                onPressed: state.isBusy || _openingDetails || _confirmingStatus
                    ? null
                    : _refreshCard,

                icon: const Icon(Icons.refresh_rounded, color: AppColors.cyan),
              );
            },
          ),
        ],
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
                  if ((state.isBusy || state.card == null) && _showDetails) {
                    setState(() {
                      _showDetails = false;
                    });
                  }
                },
                builder: (context, state) {
                  final cubit = context.read<CardCubit>();

                  return RefreshIndicator(
                    color: AppColors.cyan,
                    backgroundColor: AppColors.surface,
                    onRefresh: _refreshCard,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                      children: [
                        const Text(
                          'My Virtual Card',

                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        const Text(
                          'Manage your virtual card.',

                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),

                        const SizedBox(height: 26),

                        if (state.status == CardStatus.initial ||
                            state.isLoading)
                          _buildLoading('Loading your virtual card...')
                        else if (state.isCreating)
                          _buildLoading('Creating your virtual card...')
                        else if (state.isUpdating)
                          _buildLoading('Updating your card status...')
                        else if (state.status == CardStatus.failure)
                          _buildError(
                            state.errorMessage ??
                                'Unable to load virtual card.',
                          )
                        else if (!cubit.ownsSession(widget.userId))
                          _buildError(
                            'Your session has changed. '
                            'Please login again.',
                          )
                        else if (state.isEmpty)
                          _buildEmptyState(state.canCreateCard)
                        else if (state.card != null)
                          _buildCardContent(state.card!)
                        else
                          _buildError('Virtual card is unavailable.'),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardContent(CardModel card) {
    final statusColor = card.isExpired
        ? AppColors.error
        : card.isFrozen
        ? AppColors.warning
        : AppColors.success;

    final statusIcon = card.isExpired
        ? Icons.event_busy_rounded
        : card.isFrozen
        ? Icons.ac_unit_rounded
        : Icons.check_circle_outline_rounded;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VirtualCard(card: card, showDetails: _showDetails),

        const SizedBox(height: 20),

        Row(
          children: [
            Icon(statusIcon, color: statusColor, size: 20),

            const SizedBox(width: 8),

            Text(
              card.status,

              style: TextStyle(
                color: statusColor,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),

            const Spacer(),

            const Text(
              'Virtual Debit Card',

              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),

        if (card.isFrozen && !card.isExpired) ...[
          const SizedBox(height: 18),

          _buildFrozenNotice(),
        ],

        const SizedBox(height: 28),

        const Text(
          'Card Controls',

          style: TextStyle(
            color: AppColors.white,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: _buildActionButton(
                icon: _showDetails
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,

                label: _showDetails ? 'Hide Details' : 'Show Details',
                onTap: _openingDetails || _confirmingStatus
                    ? null
                    : _toggleDetails,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: _buildActionButton(
                icon: Icons.credit_card_rounded,
                label: 'Card Information',
                onTap: _openingDetails || _confirmingStatus
                    ? null
                    : _openCardDetails,
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        _buildFreezeControl(card),
      ],
    );
  }

  Widget _buildFreezeControl(CardModel card) {
    final isExpired = card.isExpired;

    final canChangeStatus =
        !isExpired && !_confirmingStatus && !_openingDetails;

    final iconColor = isExpired
        ? AppColors.textMuted
        : card.isFrozen
        ? AppColors.success
        : AppColors.cyan;

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.glassBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        enabled: canChangeStatus,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            isExpired
                ? Icons.event_busy_rounded
                : card.isFrozen
                ? Icons.lock_open_rounded
                : Icons.ac_unit_rounded,

            color: iconColor,
            size: 24,
          ),
        ),
        title: Text(
          isExpired
              ? 'Card Expired'
              : card.isFrozen
              ? 'Unfreeze Card'
              : 'Freeze Card',

          style: const TextStyle(
            color: AppColors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            isExpired
                ? 'Status controls are unavailable.'
                : card.isFrozen
                ? 'Reactivate your virtual card'
                : 'Temporarily deactivate your virtual card',

            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ),
        trailing: Icon(
          isExpired
              ? Icons.lock_outline_rounded
              : Icons.arrow_forward_ios_rounded,

          color: AppColors.textSecondary,
          size: 16,
        ),
        onTap: canChangeStatus ? _confirmCardStatus : null,
      ),
    );
  }

  Widget _buildFrozenNotice() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.25)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.ac_unit_rounded, color: AppColors.warning, size: 22),

          SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your card is frozen',

                  style: TextStyle(
                    color: AppColors.warning,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                SizedBox(height: 6),

                Text(
                  'You can unfreeze your virtual card anytime. '
                  'Your balance and money transfers '
                  'remain unaffected.',

                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.glassBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 20),
          child: Column(
            children: [
              Icon(
                icon,

                color: onTap == null ? AppColors.textMuted : AppColors.cyan,
                size: 27,
              ),

              const SizedBox(height: 12),

              Text(
                label,

                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool canCreate) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        children: [
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              color: AppColors.cyan.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.credit_card_rounded,

              color: AppColors.cyan,
              size: 44,
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'No Virtual Card Yet',

            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.white,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 12),

          const Text(
            'Create your virtual card '
            'and explore digital card management.',

            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.6,
            ),
          ),

          const SizedBox(height: 26),

          Container(
            decoration: BoxDecoration(
              gradient: AppGradients.primary,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ElevatedButton.icon(
              onPressed: canCreate ? _createCard : null,
              icon: const Icon(Icons.add_card_rounded),
              label: const Text('Create Virtual Card'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: AppColors.white,
                shadowColor: Colors.transparent,
                minimumSize: const Size(double.infinity, 54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          const Text(
            'Free  card. No balance deduction.',

            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildLoading(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 80),
      child: Column(
        children: [
          const CircularProgressIndicator(color: AppColors.cyan),

          const SizedBox(height: 22),

          Text(
            message,

            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 50),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,

            color: AppColors.warning,
            size: 50,
          ),

          const SizedBox(height: 18),

          const Text(
            'Unable to manage card',

            style: TextStyle(
              color: AppColors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            message,

            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 16),

          TextButton(
            onPressed: _confirmingStatus ? null : _refreshCard,
            child: const Text('Retry', style: TextStyle(color: AppColors.cyan)),
          ),
        ],
      ),
    );
  }
}
