import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../cubit/qr_payment_cubit.dart';
import '../cubit/qr_payment_state.dart';
import '../models/qr_payment_model.dart';

class MyQrScreen extends StatelessWidget {
  const MyQrScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = getIt<FirebaseAuth>().currentUser?.uid ?? '';

    return BlocProvider<QrPaymentCubit>(
      create: (_) => getIt<QrPaymentCubit>()..loadMyQrCode(userId),
      child: MyQrView(userId: userId),
    );
  }
}

class MyQrView extends StatelessWidget {
  final String userId;

  const MyQrView({super.key, required this.userId});

  Future<void> _copyAccountNumber(
    BuildContext context,
    String transferCode,
  ) async {
    try {
      await Clipboard.setData(ClipboardData(text: transferCode));

      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Account number copied successfully.')),
        );
    } catch (_) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to copy account number.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My Payment QR'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: Center(
          child: SizedBox(
            width: 720,
            height: double.infinity,
            child: SafeArea(
              child: StreamBuilder<User?>(
                stream: getIt<FirebaseAuth>().authStateChanges(),
                initialData: getIt<FirebaseAuth>().currentUser,
                builder: (context, authSnapshot) {
                  if (authSnapshot.hasError ||
                      userId.isEmpty ||
                      authSnapshot.data?.uid != userId) {
                    return const Center(
                      child: Text(
                        'Your login session has changed.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.white),
                      ),
                    );
                  }

                  return BlocBuilder<QrPaymentCubit, QrPaymentState>(
                    builder: (context, state) {
                      if (state.status == QrPaymentStatus.loading ||
                          state.status == QrPaymentStatus.initial) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.cyan,
                          ),
                        );
                      }

                      if (state.status == QrPaymentStatus.failure) {
                        return _buildError(
                          context,
                          state.errorMessage ?? 'Unable to generate QR code.',
                        );
                      }

                      final qrPayment = state.qrPayment;

                      if (qrPayment == null) {
                        return _buildError(
                          context,
                          'Payment QR is unavailable.',
                        );
                      }

                      return _buildQrContent(context, qrPayment);
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQrContent(BuildContext context, QrPaymentModel qrPayment) {
    return RefreshIndicator(
      color: AppColors.cyan,
      onRefresh: () {
        return context.read<QrPaymentCubit>().loadMyQrCode(userId);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),

            Center(
              child: Container(
                height: 74,
                width: 74,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppGradients.primary,
                ),
                child: const Icon(
                  Icons.qr_code_rounded,
                  color: AppColors.white,
                  size: 38,
                ),
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'Receive Money',

              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.white,
                fontSize: 27,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            const Text(
              'Show your personal QR code '
              'to receive virtual funds.',

              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                height: 1.5,
              ),
            ),

            const SizedBox(height: 28),

            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: [
                  const Text(
                    'QR Payments',

                    style: TextStyle(
                      color: AppColors.cyan,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'My Personal Payment QR',

                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),

                  const SizedBox(height: 22),

                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 270),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: QrImageView(
                            data: qrPayment.qrData,
                            version: QrVersions.auto,
                            backgroundColor: Colors.white,
                            padding: const EdgeInsets.all(24),
                            errorCorrectionLevel: QrErrorCorrectLevel.M,
                            eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: Colors.black,
                            ),
                            dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: Colors.black,
                            ),
                            semanticsLabel: 'Payment QR code',
                            errorStateBuilder: (context, error) {
                              return const Center(
                                child: Text(
                                  'Unable to display QR.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.black),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 22),

                  const Text(
                    'Scan to Pay',

                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: AppColors.success,
                        size: 17,
                      ),

                      SizedBox(width: 6),

                      Text(
                        'Registered account number',

                        style: TextStyle(
                          color: AppColors.success,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Virtual Account Number',

                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          qrPayment.transferCode,

                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),

                      IconButton(
                        tooltip: 'Copy account number',
                        icon: const Icon(
                          Icons.copy_rounded,
                          color: AppColors.cyan,
                        ),
                        onPressed: () {
                          _copyAccountNumber(context, qrPayment.transferCode);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            ElevatedButton.icon(
              onPressed: () {
                _copyAccountNumber(context, qrPayment.transferCode);
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy Account Number'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.purple,
                foregroundColor: AppColors.white,
                minimumSize: const Size(double.infinity, 54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),

            const SizedBox(height: 14),

            OutlinedButton.icon(
              onPressed: () {
                context.read<QrPaymentCubit>().loadMyQrCode(userId);
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh QR Code'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.cyan,
                minimumSize: const Size(double.infinity, 54),
                side: const BorderSide(color: AppColors.cyan),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),

            const SizedBox(height: 22),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.glass,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.shield_outlined, color: AppColors.cyan, size: 24),

                  SizedBox(width: 12),

                  Expanded(
                    child: Text(
                      'This QR code identifies your '
                      'account for receiving money. '
                      'Never share your transaction PIN '
                      'or account password.',

                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context, String message) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: AppColors.error,
              size: 55,
            ),

            const SizedBox(height: 18),

            const Text(
              'QR Code Unavailable',

              style: TextStyle(
                color: AppColors.white,
                fontSize: 22,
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
              ),
            ),

            const SizedBox(height: 24),

            ElevatedButton.icon(
              onPressed: () {
                context.read<QrPaymentCubit>().loadMyQrCode(userId);
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.purple,
                foregroundColor: AppColors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
