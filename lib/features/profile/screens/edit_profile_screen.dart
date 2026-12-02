import 'package:finetech_app/shared/widgets/custom_app_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import '../repository/profile_repository.dart';

class EditProfileScreen extends StatefulWidget {
  final String userId;

  final String initialName;

  const EditProfileScreen({
    super.key,
    required this.userId,
    required this.initialName,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _nameController.dispose();

    super.dispose();
  }

  String? _validateName(String? value) {
    try {
      ProfileRepository.validateDisplayName(value ?? '');

      return null;
    } on ProfileException catch (e) {
      return e.message;
    }
  }

  Future<void> _saveChanges() async {
    final cubit = context.read<ProfileCubit>();

    if (!cubit.ownsSession(widget.userId) || !cubit.state.canEditProfile) {
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    final updated = await cubit.updateDisplayName(_nameController.text);

    if (!mounted || !cubit.ownsSession(widget.userId)) {
      return;
    }

    if (updated && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(heading: 'Edit Profile'),
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: Center(
          child: SizedBox(
            width: 720,
            height: double.infinity,
            child: SafeArea(
              child: BlocBuilder<ProfileCubit, ProfileState>(
                builder: (context, state) {
                  final cubit = context.read<ProfileCubit>();

                  final profile = state.profile;

                  if (!cubit.ownsSession(widget.userId) || profile == null) {
                    return _buildUnavailable(
                      state.errorMessage ??
                          'Profile information is unavailable.',
                    );
                  }

                  return Form(
                    key: _formKey,
                    child: ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,

                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
                      children: [
                        Center(
                          child: Container(
                            width: 100,
                            height: 100,
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              gradient: AppGradients.primary,
                              shape: BoxShape.circle,
                            ),
                            child: CircleAvatar(
                              backgroundColor: AppColors.surfaceLight,
                              child: Text(
                                profile.initials,

                                style: const TextStyle(
                                  color: AppColors.white,
                                  fontSize: 30,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 30),

                        const Text(
                          'Personal Information',

                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        const Text(
                          'Update your display name.',

                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),

                        const SizedBox(height: 26),

                        const Text(
                          'Display Name',

                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),

                        const SizedBox(height: 10),

                        TextFormField(
                          controller: _nameController,
                          enabled: !state.isBusy,
                          maxLength: 60,
                          keyboardType: TextInputType.name,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          validator: _validateName,
                          onFieldSubmitted: (_) {
                            _saveChanges();
                          },
                          cursorColor: AppColors.cyan,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 15,
                          ),
                          decoration: _inputDecoration(
                            hint: 'Enter display name',
                            icon: Icons.person_outline_rounded,
                          ),
                        ),

                        const SizedBox(height: 20),

                        const Text(
                          'Email Address',

                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),

                        const SizedBox(height: 10),

                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.glassBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.email_outlined,
                                color: AppColors.textMuted,
                                size: 22,
                              ),

                              const SizedBox(width: 12),

                              Expanded(
                                child: Text(
                                  profile.email.isEmpty
                                      ? 'Unavailable'
                                      : profile.email,

                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 14,
                                  ),
                                ),
                              ),

                              const SizedBox(width: 10),

                              const Icon(
                                Icons.lock_outline_rounded,
                                color: AppColors.textMuted,
                                size: 18,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 10),

                        const Text(
                          'Email address cannot be changed here.',

                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),

                        if (state.errorMessage != null) ...[
                          const SizedBox(height: 18),

                          Text(
                            state.errorMessage!,

                            style: const TextStyle(
                              color: AppColors.error,
                              fontSize: 12,
                            ),
                          ),
                        ],

                        const SizedBox(height: 30),

                        Container(
                          decoration: BoxDecoration(
                            gradient: AppGradients.primary,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: ElevatedButton.icon(
                            onPressed: state.canEditProfile
                                ? _saveChanges
                                : null,
                            icon: state.isUpdating
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.white,
                                    ),
                                  )
                                : const Icon(Icons.check_rounded),

                            label: Text(
                              state.isUpdating
                                  ? 'Saving Changes...'
                                  : 'Save Changes',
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

                        const SizedBox(height: 18),

                        const Text(
                          'Changing your display name will not '
                          'modify your bank account details.',

                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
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

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    OutlineInputBorder border(Color color) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color),
      );
    }

    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.textMuted),
      prefixIcon: Icon(icon, color: AppColors.cyan),
      filled: true,
      fillColor: AppColors.surface,
      counterStyle: const TextStyle(color: AppColors.textMuted),
      errorStyle: const TextStyle(color: AppColors.error),
      errorMaxLines: 2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      enabledBorder: border(AppColors.glassBorder),
      focusedBorder: border(AppColors.cyan),
      disabledBorder: border(AppColors.glassBorder),
      errorBorder: border(AppColors.error),
      focusedErrorBorder: border(AppColors.error),
    );
  }

  Widget _buildUnavailable(String message) {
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

            const SizedBox(height: 12),

            const Text(
              'Return to your profile and refresh.',

              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),

            const SizedBox(height: 16),

            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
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
