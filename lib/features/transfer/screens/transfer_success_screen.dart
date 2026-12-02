import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';
import '../bloc/transfer_bloc.dart';

class TransferSuccessScreen extends StatelessWidget {
  const TransferSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final transfer = context.read<TransferBloc>().state.result;

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Container(
          width: double.infinity,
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
                    final minHeight = 680.0 * (scale < 1 ? 1.0 : scale);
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
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Spacer(),

                              const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.cyan,
                                size: 96,
                              ),
                              const SizedBox(height: 26),

                              const Text(
                                'Virtual Transfer Successful!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.white,
                                  fontSize: 27,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const SizedBox(height: 14),

                              Text(
                                transfer == null
                                    ? 'Virtual transfer completed.'
                                    : 'PKR ${transfer.amount} sent to '
                                          '${transfer.recipientName}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),

                              const SizedBox(height: 30),

                              if (transfer != null)
                                Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    gradient: AppGradients.balanceCard,
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                  child: Column(
                                    children: [
                                      const Text(
                                        'Transfer ID',
                                        style: TextStyle(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      SelectableText(
                                        transfer.transferId,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: AppColors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                              const Spacer(),

                              ElevatedButton(
                                onPressed: () async {
                                  try {
                                    await context
                                        .read<TransferBloc>()
                                        .acknowledgeSuccess();
                                  } catch (_) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Unable to clear saved transfer. Please retry.',
                                              ),
                                            ),
                                          );
                                    }
                                    return;
                                  }
                                  if (!context.mounted) return;
                                  Navigator.of(context)
                                      .popUntil((route) => route.isFirst);
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.purple,
                                  foregroundColor: AppColors.white,
                                  minimumSize: const Size(double.infinity, 54),
                                ),
                                child: const Text('Back to Dashboard'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
