import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/pin_cubit.dart';
import '../cubit/pin_state.dart';

import '../screens/forget_pin_screen.dart';

import 'pin_input_field.dart';

class PinForm extends StatefulWidget {
  final bool changePin;

  const PinForm({super.key, this.changePin = false});

  @override
  State<PinForm> createState() => _PinFormState();
}

class _PinFormState extends State<PinForm> {
  final _formKey = GlobalKey<FormState>();

  final _oldPinController = TextEditingController();

  final _pinController = TextEditingController();

  final _confirmPinController = TextEditingController();

  final _passwordController = TextEditingController();

  bool _openingRecovery = false;

  void _clearFields() {
    _oldPinController.clear();
    _pinController.clear();
    _confirmPinController.clear();
    _passwordController.clear();
  }

  @override
  void dispose() {
    _oldPinController.dispose();
    _pinController.dispose();
    _confirmPinController.dispose();
    _passwordController.dispose();

    super.dispose();
  }

  Future<void> _submit() async {
    if (_openingRecovery ||
        context.read<PinCubit>().state.status == PinStatus.loading) {
      return;
    }

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    final oldPin = _oldPinController.text;

    final pin = _pinController.text;

    final confirmPin = _confirmPinController.text;

    final password = _passwordController.text;

    if (pin != confirmPin) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('PINs do not match.')));

      return;
    }

    if (widget.changePin && oldPin == pin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a different new PIN.')),
      );

      return;
    }

    FocusScope.of(context).unfocus();

    final cubit = context.read<PinCubit>();

    _clearFields();

    if (widget.changePin) {
      await cubit.changePin(
        oldPin: oldPin,
        newPin: pin,
        confirmPin: confirmPin,
        password: password,
      );
    } else {
      await cubit.createPin(
        pin: pin,
        confirmPin: confirmPin,
        password: password,
      );
    }
  }

  Future<void> _openForgotPin() async {
    if (!widget.changePin ||
        _openingRecovery ||
        context.read<PinCubit>().state.status == PinStatus.loading) {
      return;
    }

    FocusScope.of(context).unfocus();

    _clearFields();

    setState(() {
      _openingRecovery = true;
    });

    bool resetCompleted = false;

    try {
      final result = await Navigator.push<bool>(
        context,

        MaterialPageRoute<bool>(builder: (_) => const ForgotPinScreen()),
      );

      resetCompleted = result == true;
    } finally {
      if (mounted) {
        setState(() {
          _openingRecovery = false;
        });
      }
    }

    if (!mounted) return;

    if (resetCompleted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.changePin ? 'Change PIN' : 'Create PIN';

    return BlocConsumer<PinCubit, PinState>(
      listener: (context, state) {
        if (state.status == PinStatus.failure) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: const Color(0xFFB3263C),
                behavior: SnackBarBehavior.floating,
              ),
            );
        }

        if (state.status == PinStatus.success) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: const Color(0xFF16865A),
                behavior: SnackBarBehavior.floating,
              ),
            );

          Navigator.of(context).pop(true);
        }
      },
      builder: (context, state) {
        final isLoading = state.status == PinStatus.loading;

        final isBusy = isLoading || _openingRecovery;

        return PopScope(
          canPop: !isBusy,
          child: Scaffold(
            backgroundColor: const Color(0xFF0B1023),
            appBar: AppBar(
              backgroundColor: const Color(0xFF0B1023),
              foregroundColor: Colors.white,
              elevation: 0,
              automaticallyImplyLeading: !isBusy,
              title: const Text(
                'Transaction Security',

                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
            ),
            body: Container(
              width: double.infinity,
              height: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0B1023),
                    Color(0xFF20163D),
                    Color(0xFF10172D),
                  ],
                ),
              ),
              child: Center(
                child: SizedBox(
                  width: 720,
                  height: double.infinity,
                  child: SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 20),

                            Center(
                              child: Container(
                                height: 86,
                                width: 86,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF7955DB),
                                      Color(0xFF3E287C),
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF7955DB)
                                          .withValues(alpha: 0.30),

                                      blurRadius: 30,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  widget.changePin
                                      ? Icons.lock_reset_rounded
                                      : Icons.shield_outlined,

                                  size: 42,
                                  color: Colors.white,
                                ),
                              ),
                            ),

                            const SizedBox(height: 24),

                            Text(
                              title,

                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 10),

                            Text(
                              widget.changePin
                                  ? 'Update your existing '
                                        'transaction PIN.'
                                  : 'Create a secure 6-digit PIN '
                                        'to authorize your transactions.',

                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFB7BBD1),
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),

                            const SizedBox(height: 32),

                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.10),
                                ),
                              ),
                              child: Column(
                                children: [
                                  if (widget.changePin) ...[
                                    PinInputField(
                                      controller: _oldPinController,
                                      label: 'Current PIN',
                                      enabled: !isBusy,
                                    ),

                                    const SizedBox(height: 18),
                                  ],

                                  PinInputField(
                                    controller: _pinController,
                                    label: widget.changePin
                                        ? 'New PIN'
                                        : 'Enter PIN',

                                    enabled: !isBusy,
                                  ),

                                  const SizedBox(height: 18),

                                  PinInputField(
                                    controller: _confirmPinController,
                                    label: widget.changePin
                                        ? 'Confirm New PIN'
                                        : 'Confirm PIN',

                                    enabled: !isBusy,
                                  ),

                                  const SizedBox(height: 18),

                                  PinInputField(
                                    controller: _passwordController,
                                    label: 'Account Password',
                                    isPassword: true,
                                    enabled: !isBusy,
                                  ),

                                  const SizedBox(height: 14),

                                  const Text(
                                    'Your account password is '
                                    'required to confirm your identity.',

                                    style: TextStyle(
                                      color: Color(0xFFB7BBD1),
                                      fontSize: 12,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 28),

                            Container(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF7955DB),
                                    Color(0xFF5364E8),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: ElevatedButton(
                                onPressed: isBusy ? null : _submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: Colors.black26,
                                  elevation: 0,
                                  minimumSize: const Size(double.infinity, 56),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: isLoading
                                    ? const SizedBox(
                                        height: 24,
                                        width: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        title,

                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 16,
                                        ),
                                      ),
                              ),
                            ),

                            if (widget.changePin) ...[
                              const SizedBox(height: 16),

                              TextButton.icon(
                                onPressed: isBusy ? null : _openForgotPin,
                                icon: const Icon(
                                  Icons.lock_reset_rounded,
                                  size: 21,
                                ),
                                label: const Text(
                                  'Forgot Transaction PIN?',

                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF67E8F9),
                                ),
                              ),
                            ],

                            const SizedBox(height: 24),

                            const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.verified_user_outlined,
                                  size: 17,
                                  color: Color(0xFFBBA1FF),
                                ),

                                SizedBox(width: 8),

                                Flexible(
                                  child: Text(
                                    'Never share your transaction PIN.',

                                    style: TextStyle(
                                      color: Color(0xFFB7BBD1),
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
