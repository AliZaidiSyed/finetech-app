import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../cubit/transaction_details_cubit.dart';
import '../cubit/transaction_details_state.dart';

import '../models/transaction_model.dart';

import '../services/transaction_receipt_service.dart';

class TransactionReceiptScreen extends StatelessWidget {
  final String userId;

  final String transactionId;

  const TransactionReceiptScreen({
    super.key,
    required this.userId,
    required this.transactionId,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<TransactionDetailsCubit>(
      create: (_) =>
          getIt<TransactionDetailsCubit>()
            ..loadTransaction(userId: userId, transactionId: transactionId),

      child: TransactionReceiptView(
        userId: userId,
        transactionId: transactionId,
      ),
    );
  }
}

class TransactionReceiptView extends StatelessWidget {
  final String userId;

  final String transactionId;

  const TransactionReceiptView({
    super.key,
    required this.userId,
    required this.transactionId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Transaction Receipt'),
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
              child:
                  BlocBuilder<TransactionDetailsCubit, TransactionDetailsState>(
                    builder: (context, state) {
                      final cubit = context.read<TransactionDetailsCubit>();

                      if (state.status == TransactionDetailsStatus.initial ||
                          state.isLoading) {
                        return const _ReceiptLoadingView(
                          message: 'Verifying transaction...',
                        );
                      }

                      final transaction = state.transaction;

                      if (transaction == null ||
                          !state.canGenerateReceipt ||
                          !cubit.ownsSession(userId) ||
                          transaction.id != transactionId) {
                        return _ReceiptErrorView(
                          message:
                              state.errorMessage ??
                              'Receipt access is unavailable.',

                          onRetry: () {
                            cubit.loadTransaction(
                              userId: userId,
                              transactionId: transactionId,
                            );
                          },
                        );
                      }

                      return _PrivateReceiptView(
                        key: ValueKey('${userId}_${transaction.id}'),
                        userId: userId,
                        transaction: transaction,
                        detailsCubit: cubit,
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

class _PrivateReceiptView extends StatefulWidget {
  final String userId;

  final TransactionModel transaction;

  final TransactionDetailsCubit detailsCubit;

  const _PrivateReceiptView({
    super.key,
    required this.userId,
    required this.transaction,
    required this.detailsCubit,
  });

  @override
  State<_PrivateReceiptView> createState() => _PrivateReceiptViewState();
}

class _PrivateReceiptViewState extends State<_PrivateReceiptView> {
  final TransactionReceiptService _receiptService =
      getIt<TransactionReceiptService>();

  late Future<Uint8List> _receiptFuture;

  bool _isSharing = false;

  @override
  void initState() {
    super.initState();

    _receiptFuture = _downloadReceipt();
  }

  bool get _canAccessReceipt {
    final cubit = widget.detailsCubit;

    return mounted &&
        cubit.ownsSession(widget.userId) &&
        cubit.state.canGenerateReceipt &&
        cubit.state.transaction == widget.transaction;
  }

  Future<Uint8List> _downloadReceipt() async {
    if (!_canAccessReceipt) {
      throw const TransactionReceiptException('Receipt access is unavailable.');
    }

    final bytes = await _receiptService.generateReceipt(
      userId: widget.userId,
      transaction: widget.transaction,
    );

    if (!_canAccessReceipt) {
      throw const TransactionReceiptException('Your session has changed.');
    }

    return bytes;
  }

  void _retryDownload() {
    if (!_canAccessReceipt) return;

    setState(() {
      _receiptFuture = _downloadReceipt();
    });
  }

  Future<void> _shareReceipt(Uint8List bytes) async {
    if (_isSharing || !_canAccessReceipt) {
      return;
    }

    setState(() {
      _isSharing = true;
    });

    try {
      if (!_canAccessReceipt) return;

      await Printing.sharePdf(
        bytes: bytes,
        filename: _receiptService.getFileName(widget.transaction),
      );
    } catch (_) {
      if (!mounted || !_canAccessReceipt) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to share receipt. '
            'Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSharing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_canAccessReceipt) {
      return const _ReceiptErrorView(message: 'Your session has changed.');
    }

    return FutureBuilder<Uint8List>(
      future: _receiptFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _ReceiptLoadingView(
            message: 'Preparing secure PDF receipt...',
          );
        }

        if (snapshot.hasError) {
          final error = snapshot.error;

          final message = error is TransactionReceiptException
              ? error.message
              : 'Unable to download receipt.';

          return _ReceiptErrorView(message: message, onRetry: _retryDownload);
        }

        final bytes = snapshot.data;

        if (bytes == null || bytes.isEmpty || !_canAccessReceipt) {
          return _ReceiptErrorView(
            message: 'Receipt is not available.',
            onRetry: _retryDownload,
          );
        }

        return LayoutBuilder(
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                      child: Column(
                        children: [
                          const Text(
                            'PDF Receipt',

                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 12),

                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.success.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.success.withValues(
                                  alpha: 0.25,
                                ),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.lock_outline_rounded,

                                  color: AppColors.success,
                                  size: 16,
                                ),

                                SizedBox(width: 8),

                                Text(
                                  'Saved to Private Storage',

                                  style: TextStyle(
                                    color: AppColors.success,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 10),

                          const Text(
                            'Your receipt is ready to preview.',

                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                    Expanded(
                      child: PdfPreview(
                        key: ValueKey(widget.transaction.id),
                        build: (_) async {
                          if (!_canAccessReceipt) {
                            throw const TransactionReceiptException(
                              'Receipt access is unavailable.',
                            );
                          }

                          return bytes;
                        },
                        initialPageFormat: PdfPageFormat.a4,
                        canChangePageFormat: false,
                        canChangeOrientation: false,
                        canDebug: false,
                        allowPrinting: false,
                        allowSharing: false,
                        useActions: false,
                        pdfFileName: _receiptService.getFileName(
                          widget.transaction,
                        ),
                        scrollViewDecoration: const BoxDecoration(
                          color: AppColors.surface,
                        ),
                        loadingWidget: const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.cyan,
                          ),
                        ),
                        onError: (context, error) {
                          return const Center(
                            child: Text(
                              'Unable to preview receipt.',

                              style: TextStyle(color: AppColors.white),
                            ),
                          );
                        },
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              gradient: AppGradients.primary,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: ElevatedButton.icon(
                              onPressed: _isSharing
                                  ? null
                                  : () => _shareReceipt(bytes),

                              icon: _isSharing
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.white,
                                      ),
                                    )
                                  : const Icon(Icons.share_rounded),

                              label: Text(
                                _isSharing
                                    ? 'Preparing...'
                                    : 'Share PDF Receipt',
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                foregroundColor: AppColors.white,
                                shadowColor: Colors.transparent,
                                disabledBackgroundColor: AppColors.surfaceLight,
                                disabledForegroundColor: AppColors.textMuted,
                                minimumSize: const Size(double.infinity, 54),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          const Text(
                            'Your cloud receipt is private. '
                            'Only share downloaded copies '
                            'with trusted recipients.',

                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ReceiptLoadingView extends StatelessWidget {
  final String message;

  const _ReceiptLoadingView({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: AppColors.cyan),

          const SizedBox(height: 20),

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
}

class _ReceiptErrorView extends StatelessWidget {
  final String message;

  final VoidCallback? onRetry;

  const _ReceiptErrorView({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,

              color: AppColors.warning,
              size: 48,
            ),

            const SizedBox(height: 18),

            Text(
              message,

              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                height: 1.5,
              ),
            ),

            if (onRetry != null) ...[
              const SizedBox(height: 14),

              TextButton(
                onPressed: onRetry,
                child: const Text(
                  'Retry',

                  style: TextStyle(color: AppColors.cyan),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
