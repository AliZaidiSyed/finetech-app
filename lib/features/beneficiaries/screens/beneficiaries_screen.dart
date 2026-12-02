import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../../auth/bloc/auth_bloc.dart';

import '../cubit/beneficiary_cubit.dart';
import '../cubit/beneficiary_state.dart';
import '../models/beneficiary_model.dart';
import 'add_beneficiary_screen.dart';

class BeneficiariesScreen extends StatelessWidget {
  const BeneficiariesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = context.read<AuthBloc>().state.user?.uid ?? '';

    return BlocProvider<BeneficiaryCubit>(
      create: (_) => getIt<BeneficiaryCubit>()..loadBeneficiaries(userId),
      child: _BeneficiariesView(userId: userId),
    );
  }
}

class _BeneficiariesView extends StatefulWidget {
  final String userId;

  const _BeneficiariesView({required this.userId});

  @override
  State<_BeneficiariesView> createState() => _BeneficiariesViewState();
}

class _BeneficiariesViewState extends State<_BeneficiariesView> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openForm([BeneficiaryModel? beneficiary]) {
    final cubit = context.read<BeneficiaryCubit>();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: AddBeneficiaryScreen(
            userId: widget.userId,
            beneficiary: beneficiary,
          ),
        ),
      ),
    );
  }

  Future<void> _delete(BeneficiaryModel beneficiary) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Beneficiary?'),
        content: Text(
          'Remove ${beneficiary.name} from '
          'your saved beneficiaries?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final deleted = await context.read<BeneficiaryCubit>().removeBeneficiary(
      uid: widget.userId,
      beneficiaryId: beneficiary.id,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          deleted
              ? 'Beneficiary deleted successfully.'
              : 'Unable to delete beneficiary.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Beneficiaries')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.purple,
        foregroundColor: AppColors.white,
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add Payee'),
      ),
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: Center(
          child: SizedBox(
            width: 720,
            height: double.infinity,
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: TextField(
                      controller: _searchController,
                      style: const TextStyle(color: AppColors.white),
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value.trim().toLowerCase();
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Search beneficiaries',
                        prefixIcon: const Icon(
                          Icons.search,
                          color: AppColors.cyan,
                        ),
                        filled: true,
                        fillColor: AppColors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),

                  Expanded(
                    child: BlocBuilder<BeneficiaryCubit, BeneficiaryState>(
                      builder: (context, state) {
                        if (state.status == BeneficiaryStatus.loading) {
                          return const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.cyan,
                            ),
                          );
                        }

                        if (state.status == BeneficiaryStatus.failure) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.error_outline,
                                    color: AppColors.cyan,
                                    size: 48,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    state.errorMessage ??
                                        'Unable to load payees.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AppColors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  ElevatedButton(
                                    onPressed: () {
                                      context
                                          .read<BeneficiaryCubit>()
                                          .loadBeneficiaries(widget.userId);
                                    },
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final filtered = state.beneficiaries.where((
                          beneficiary,
                        ) {
                          final searchText = [
                            beneficiary.name,
                            beneficiary.displayBankName,
                            beneficiary.accountNumber,
                          ].join(' ').toLowerCase();

                          return searchText.contains(_searchQuery);
                        }).toList();

                        if (filtered.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.people_outline,
                                    size: 64,
                                    color: AppColors.cyan,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    _searchQuery.isEmpty
                                        ? 'No beneficiaries yet'
                                        : 'No matching beneficiaries',
                                    style: const TextStyle(
                                      color: AppColors.white,
                                      fontSize: 18,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Add your first payee '
                                    'using the button below.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        return ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final beneficiary = filtered[index];

                            return Container(
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: AppColors.purple.withValues(
                                        alpha: 0.20,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Icon(
                                      Icons.person_outline,
                                      color: AppColors.cyan,
                                    ),
                                  ),
                                  const SizedBox(width: 12),

                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          beneficiary.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppColors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          beneficiary.displayBankName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          beneficiary.maskedAccountNumber,
                                          style: const TextStyle(
                                            color: AppColors.cyan,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  IconButton(
                                    tooltip: 'Edit',
                                    onPressed: () => _openForm(beneficiary),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      color: AppColors.cyan,
                                    ),
                                  ),

                                  IconButton(
                                    tooltip: 'Delete',
                                    onPressed: state.deletingId != null
                                        ? null
                                        : () => _delete(beneficiary),
                                    icon: state.deletingId == beneficiary.id
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.cyan,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.delete_outline,
                                            color: AppColors.white,
                                          ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
