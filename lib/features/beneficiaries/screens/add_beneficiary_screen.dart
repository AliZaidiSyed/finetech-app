import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../cubit/beneficiary_cubit.dart';
import '../cubit/beneficiary_state.dart';
import '../models/beneficiary_model.dart';

class AddBeneficiaryScreen extends StatefulWidget {
  final String userId;
  final BeneficiaryModel? beneficiary;

  const AddBeneficiaryScreen({
    super.key,
    required this.userId,
    this.beneficiary,
  });

  @override
  State<AddBeneficiaryScreen> createState() => _AddBeneficiaryScreenState();
}

class _AddBeneficiaryScreenState extends State<AddBeneficiaryScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _bankController;
  late final TextEditingController _accountController;

  bool get isEditing => widget.beneficiary != null;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(
      text: widget.beneficiary?.name ?? '',
    );

    _bankController = TextEditingController(
      text: widget.beneficiary?.displayBankName ?? '',
    );

    _accountController = TextEditingController(
      text: widget.beneficiary?.accountNumber ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bankController.dispose();
    _accountController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final saved = await context.read<BeneficiaryCubit>().saveBeneficiary(
      uid: widget.userId,
      beneficiaryId: widget.beneficiary?.id,
      name: _nameController.text,
      bankName: BeneficiaryModel.storageBankName(_bankController.text),
      accountNumber: _accountController.text,
    );

    if (!mounted) return;

    if (saved) {
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to save beneficiary. Try again.')),
      );
    }
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String? Function(String?) validator,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      style: const TextStyle(color: AppColors.white),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: AppColors.cyan),
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Beneficiary' : 'Add Beneficiary'),
      ),
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.person_add_alt_1_rounded,
                        color: AppColors.cyan,
                        size: 60,
                      ),
                      const SizedBox(height: 18),

                      Text(
                        isEditing ? 'Update Payee Details' : 'Add New Payee',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),

                      const Text(
                        'Save a payee account '
                        'for future transfers.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 32),

                      _field(
                        controller: _nameController,
                        label: 'Beneficiary Name',
                        icon: Icons.person_outline,
                        validator: (value) {
                          final name = value?.trim() ?? '';
                          if (name.length < 2 || name.length > 60) {
                            return 'Name must be 2–60 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      _field(
                        controller: _bankController,
                        label: 'Bank Name',
                        icon: Icons.account_balance_outlined,
                        validator: (value) {
                          final bank = value?.trim() ?? '';
                          if (bank.length < 2 || bank.length > 60) {
                            return 'Bank name must be 2–60 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      _field(
                        controller: _accountController,
                        label: 'Account Number / IBAN',
                        icon: Icons.numbers_rounded,
                        keyboardType: TextInputType.text,
                        validator: (value) {
                          final account = (value ?? '')
                              .replaceAll(RegExp(r'\s+'), '')
                              .toUpperCase();

                          if (!RegExp(r'^[A-Z0-9]{8,34}$').hasMatch(account)) {
                            return 'Use 8–34 letters or digits';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      const Text(
                        'Bank account ownership is not verified.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 28),

                      BlocBuilder<BeneficiaryCubit, BeneficiaryState>(
                        builder: (context, state) {
                          return Container(
                            decoration: BoxDecoration(
                              gradient: AppGradients.primary,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: ElevatedButton(
                              onPressed: state.isSaving ? null : _save,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(double.infinity, 54),
                              ),
                              child: state.isSaving
                                  ? const SizedBox(
                                      height: 24,
                                      width: 24,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      isEditing
                                          ? 'Update Beneficiary'
                                          : 'Save Beneficiary',
                                    ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
