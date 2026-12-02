import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../models/qr_payment_model.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  bool _scanCompleted = false;

  String? _errorMessage;

  DateTime? _lastInvalidScan;

  void _onDetect(BarcodeCapture capture) {
    if (!mounted || _scanCompleted) return;

    if (ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    bool invalidQrFound = false;

    for (final barcode in capture.barcodes) {
      if (barcode.format != BarcodeFormat.qrCode) {
        continue;
      }

      final rawValue = barcode.rawValue;

      if (rawValue == null || rawValue.isEmpty) {
        continue;
      }

      try {
        final qrPayment = QrPaymentModel.fromQrData(rawValue);

        _scanCompleted = true;

        Navigator.pop<QrPaymentModel>(context, qrPayment);

        return;
      } on FormatException {
        invalidQrFound = true;
      }
    }

    if (invalidQrFound) {
      _showInvalidQr();
    }
  }

  void _showInvalidQr() {
    if (!mounted || _scanCompleted) return;

    final now = DateTime.now();

    if (_lastInvalidScan != null &&
        now.difference(_lastInvalidScan!) < const Duration(seconds: 2)) {
      return;
    }

    _lastInvalidScan = now;

    setState(() {
      _errorMessage = 'Invalid QR code. Please scan a payment QR.';
    });
  }

  Widget _buildCameraError(BuildContext context, MobileScannerException error) {
    final permissionDenied =
        error.errorCode == MobileScannerErrorCode.permissionDenied;

    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              color: AppColors.cyan,
              size: 52,
            ),

            const SizedBox(height: 18),

            Text(
              permissionDenied
                  ? 'Camera Permission Required'
                  : 'Camera Unavailable',

              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              permissionDenied
                  ? 'Allow camera access in your device '
                        'settings, then reopen the scanner.'
                  : 'Unable to access the camera. '
                        'Please reopen the scanner.',

              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                height: 1.5,
              ),
            ),

            const SizedBox(height: 24),

            OutlinedButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.cyan),
              child: const Text('Go Back'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Scan QR Code'),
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
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                  final minHeight = 650.0 * (scale < 1 ? 1.0 : scale);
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
                      child: Column(
                        children: [
                          const SizedBox(height: 20),

                          const Text(
                            'Scan to Pay',

                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 10),

                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              'Position the payment QR '
                              'code inside the scanning frame.',

                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),
                          ),

                          const SizedBox(height: 24),

                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    final shortestSide =
                                        constraints.biggest.shortestSide;

                                    final frameSize = shortestSide * 0.72;

                                    final scanWindow = Rect.fromCenter(
                                      center: constraints.biggest.center(
                                        Offset.zero,
                                      ),
                                      width: frameSize,
                                      height: frameSize,
                                    );

                                    return Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        MobileScanner(
                                          onDetect: _onDetect,
                                          scanWindow: scanWindow,
                                          errorBuilder: _buildCameraError,
                                          placeholderBuilder: (_) =>
                                              const Center(
                                                child:
                                                    CircularProgressIndicator(
                                                      color: AppColors.cyan,
                                                    ),
                                              ),
                                        ),

                                        IgnorePointer(
                                          child: CustomPaint(
                                            painter: _QrFramePainter(
                                              scanWindow: scanWindow,
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 18),

                          if (_errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.error.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.error.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.error_outline,
                                      color: AppColors.error,
                                    ),

                                    const SizedBox(width: 10),

                                    Expanded(
                                      child: Text(
                                        _errorMessage!,

                                        style: const TextStyle(
                                          color: AppColors.error,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                          const SizedBox(height: 18),

                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 20),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.glassBorder),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.shield_outlined,
                                  color: AppColors.cyan,
                                  size: 25,
                                ),

                                SizedBox(width: 12),

                                Expanded(
                                  child: Text(
                                    'Scanning a QR code does not '
                                    'automatically transfer money.',

                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                      height: 1.5,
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
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QrFramePainter extends CustomPainter {
  final Rect scanWindow;

  const _QrFramePainter({required this.scanWindow});

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(
      scanWindow,
      const Radius.circular(18),
    );

    final background = Path()..addRect(Offset.zero & size);

    final cutout = Path()..addRRect(frame);

    final overlay = Path.combine(PathOperation.difference, background, cutout);

    canvas.drawPath(overlay, Paint()..color = Colors.black54);

    final borderPaint = Paint()
      ..color = AppColors.cyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    canvas.drawRRect(frame, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _QrFramePainter oldDelegate) =>
      oldDelegate.scanWindow != scanWindow;
}
