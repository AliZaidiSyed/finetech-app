import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';
import '../../transfer/screens/send_money_screen.dart';
import '../models/qr_payment_model.dart';
import 'my_qr_screen.dart';
import 'qr_scanner_screen.dart';

class QrPaymentScreen extends StatefulWidget {
  final double availableBalance;

  const QrPaymentScreen({super.key, required this.availableBalance});

  @override
  State<QrPaymentScreen> createState() => _QrPaymentScreenState();
}

class _QrPaymentScreenState extends State<QrPaymentScreen> {
  late final String _uid = getIt<FirebaseAuth>().currentUser?.uid ?? '';
  bool _openingRoute = false;

  bool get _sameSession =>
      _uid.isNotEmpty && getIt<FirebaseAuth>().currentUser?.uid == _uid;

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openScanner() async {
    if (_openingRoute) return;
    if (!_sameSession) {
      _showMessage('Please login again.');
      return;
    }
    setState(() => _openingRoute = true);
    try {
      final qr = await Navigator.push<QrPaymentModel>(
        context,
        MaterialPageRoute<QrPaymentModel>(
          builder: (_) => const QrScannerScreen(),
        ),
      );
      if (!mounted || qr == null) return;
      if (!_sameSession) {
        _showMessage('Your login session has changed.');
        return;
      }
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => SendMoneyScreen(
            availableBalance: widget.availableBalance,
            qrCode: qr.transferCode,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _openingRoute = false);
    }
  }

  Future<void> _openMyQr() async {
    if (_openingRoute) return;
    if (!_sameSession) {
      _showMessage('Please login again.');
      return;
    }
    setState(() => _openingRoute = true);
    try {
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(builder: (_) => const MyQrScreen()),
      );
    } finally {
      if (mounted) setState(() => _openingRoute = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('QR Payments'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
      ),
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: Center(
          child: SizedBox(
            width: 720,
            height: double.infinity,
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 20),
                    Center(
                      child: Container(
                        height: 90,
                        width: 90,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppGradients.primary,
                        ),
                        child: const Icon(
                          Icons.qr_code_2_rounded,
                          color: AppColors.white,
                          size: 46,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'QR Payments',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Send and receive virtual funds using QR codes.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 34),
                    _actionCard(
                      title: 'Scan & Pay',
                      subtitle: 'Scan a QR, review the recipient and confirm with your PIN.',
                      icon: Icons.qr_code_scanner_rounded,
                      onTap: _openingRoute ? null : _openScanner,
                    ),
                    const SizedBox(height: 18),
                    _actionCard(
                      title: 'Receive Money',
                      subtitle:
                          'Register and display your personal payment QR.',
                      icon: Icons.qr_code_rounded,
                      onTap: _openingRoute ? null : _openMyQr,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Opening Receive Money registers your display name '
                      '(or login-name prefix) for users who have your QR code.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.glass,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            color: AppColors.cyan,
                            size: 26,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Review the recipient carefully before paying. '
                              'Scanning alone does not initiate a transfer.',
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
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.glassBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                height: 58,
                width: 58,
                decoration: BoxDecoration(
                  gradient: AppGradients.primary,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: AppColors.white, size: 29),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: AppColors.cyan,
                size: 17,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
