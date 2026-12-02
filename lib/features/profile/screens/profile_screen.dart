import 'package:finetech_app/core/widgets/loading_widget.dart';
import 'package:finetech_app/shared/widgets/custom_app_bar.dart';
import 'package:finetech_app/core/widgets/glass_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../services/profile_photo_recovery.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import '../models/profile_model.dart';
import '../services/profile_photo_service.dart';
import '../widgets/profile_header.dart';

import 'edit_profile_screen.dart';

enum _PhotoAction { gallery, camera, remove }

class ProfileScreen extends StatelessWidget {
  final String userId;

  const ProfileScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ProfileCubit>(
      key: ValueKey(userId),
      create: (_) => getIt<ProfileCubit>()..loadProfile(userId),
      child: ProfileView(userId: userId),
    );
  }
}

class ProfileView extends StatefulWidget {
  final String userId;

  const ProfileView({super.key, required this.userId});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (ProfilePhotoRecovery.takeInterruptedSelection()) {
        _showMessage(
          'Previous photo selection was interrupted. '
          'Please select your profile photo again.',
        );
      }
    });
  }

  final ImagePicker _picker = ImagePicker();

  bool _openingEditProfile = false;

  bool _handlingPhoto = false;

  Future<void> _refreshProfile() async {
    final cubit = context.read<ProfileCubit>();

    if (cubit.state.isBusy || _openingEditProfile || _handlingPhoto) {
      return;
    }

    await cubit.loadProfile(widget.userId);
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surfaceLight,
          content: Text(
            message,
            style: const TextStyle(color: AppColors.white),
          ),
        ),
      );
  }

  Future<void> _openEditProfile() async {
    if (_openingEditProfile || _handlingPhoto) {
      return;
    }

    final cubit = context.read<ProfileCubit>();

    final profile = cubit.state.profile;

    if (!cubit.ownsSession(widget.userId) ||
        !cubit.state.canEditProfile ||
        profile == null) {
      return;
    }

    setState(() {
      _openingEditProfile = true;
    });

    try {
      final updated = await Navigator.push<bool>(
        context,

        MaterialPageRoute<bool>(
          builder: (_) => BlocProvider<ProfileCubit>.value(
            value: cubit,
            child: EditProfileScreen(
              userId: widget.userId,
              initialName: profile.displayName,
            ),
          ),
        ),
      );

      if (!mounted || !cubit.ownsSession(widget.userId)) {
        return;
      }

      if (updated == true && cubit.state.status == ProfileStatus.success) {
        _showMessage('Profile updated successfully.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _openingEditProfile = false;
        });
      }
    }
  }

  Future<void> _openPhotoOptions() async {
    if (_handlingPhoto || _openingEditProfile) {
      return;
    }

    final cubit = context.read<ProfileCubit>();

    if (!cubit.ownsSession(widget.userId) || !cubit.state.canChangePhoto) {
      return;
    }

    final hasPhoto = cubit.state.hasProfileImage;

    setState(() {
      _handlingPhoto = true;
    });

    try {
      final action = await showModalBottomSheet<_PhotoAction>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        builder: (sheetContext) {
          return SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Profile Photo',

                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 10),

                    const Text(
                      'Profile photos are publicly viewable '
                      'by anyone with the image link. '
                      'Do not upload sensitive documents.',

                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 18),

                    _photoOption(
                      icon: Icons.photo_library_outlined,
                      title: 'Choose from Gallery',
                      color: AppColors.cyan,
                      onTap: () =>
                          Navigator.pop(sheetContext, _PhotoAction.gallery),
                    ),

                    _photoOption(
                      icon: Icons.camera_alt_outlined,
                      title: 'Take a Photo',
                      color: AppColors.cyan,
                      onTap: () =>
                          Navigator.pop(sheetContext, _PhotoAction.camera),
                    ),

                    if (hasPhoto)
                      _photoOption(
                        icon: Icons.delete_outline_rounded,
                        title: 'Remove Photo',
                        color: AppColors.error,
                        onTap: () =>
                            Navigator.pop(sheetContext, _PhotoAction.remove),
                      ),

                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          );
        },
      );

      if (!mounted || action == null || !cubit.ownsSession(widget.userId)) {
        return;
      }

      if (action == _PhotoAction.remove) {
        await _confirmRemovePhoto(cubit);
        return;
      }

      final source = action == _PhotoAction.camera
          ? ImageSource.camera
          : ImageSource.gallery;

      final XFile? selected = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
        requestFullMetadata: false,
      );

      if (selected == null ||
          !mounted ||
          !cubit.ownsSession(widget.userId) ||
          !cubit.state.canChangePhoto) {
        return;
      }

      final length = await selected.length();

      if (!mounted || !cubit.ownsSession(widget.userId)) {
        return;
      }

      if (length > ProfilePhotoService.maxSelectedBytes) {
        _showMessage('Please select an image smaller than 8 MB.');

        return;
      }

      final bytes = await selected.readAsBytes();

      if (!mounted ||
          !cubit.ownsSession(widget.userId) ||
          !cubit.state.canChangePhoto) {
        return;
      }

      final uploaded = await cubit.uploadProfilePhoto(bytes);

      if (!mounted || !cubit.ownsSession(widget.userId)) {
        return;
      }

      if (uploaded) {
        _showMessage('Profile photo updated successfully.');
      }
    } catch (_) {
      if (mounted && cubit.ownsSession(widget.userId)) {
        _showMessage(
          'Unable to select or process the photo. '
          'Please check camera/gallery access.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _handlingPhoto = false;
        });
      }
    }
  }

  Widget _photoOption({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(
        title,

        style: TextStyle(
          color: color == AppColors.error ? AppColors.error : AppColors.white,
          fontSize: 14,
        ),
      ),
      onTap: onTap,
    );
  }

  Future<void> _confirmRemovePhoto(ProfileCubit cubit) async {
    final currentPath = cubit.state.profile?.photoPath;

    if (!cubit.ownsSession(widget.userId) || !cubit.state.canRemovePhoto) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text(
            'Remove Profile Photo?',
            style: TextStyle(color: AppColors.white),
          ),
          content: const Text(
            'Your profile will display initials instead. '
            'Previously downloaded copies cannot be recalled.',

            style: TextStyle(color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),

            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Remove',
                style: TextStyle(color: AppColors.error),
              ),
            ),
          ],
        );
      },
    );

    if (!mounted ||
        confirmed != true ||
        !cubit.ownsSession(widget.userId) ||
        !cubit.state.canRemovePhoto ||
        cubit.state.profile?.photoPath != currentPath) {
      return;
    }

    final removed = await cubit.removeProfilePhoto();

    if (!mounted || !cubit.ownsSession(widget.userId)) {
      return;
    }

    if (removed) {
      _showMessage('Profile photo removed from your profile.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        heading: 'My Profile',
        actions: [
          BlocBuilder<ProfileCubit, ProfileState>(
            builder: (context, state) {
              return IconButton(
                tooltip: 'Refresh profile',
                onPressed: state.isBusy || _handlingPhoto || _openingEditProfile
                    ? null
                    : _refreshProfile,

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
              child: BlocBuilder<ProfileCubit, ProfileState>(
                builder: (context, state) {
                  final cubit = context.read<ProfileCubit>();

                  final profile = state.profile;

                  return RefreshIndicator(
                    color: AppColors.cyan,
                    backgroundColor: AppColors.surface,
                    onRefresh: _refreshProfile,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                      children: [
                        if (state.status == ProfileStatus.initial ||
                            state.isLoading)
                          _buildLoading('Loading your profile...')
                        else if (!cubit.ownsSession(widget.userId))
                          _buildError(
                            'Your session has changed. '
                            'Please login again.',
                          )
                        else if (state.isUploadingPhoto)
                          _buildLoading('Processing and uploading photo...')
                        else if (state.isRemovingPhoto)
                          _buildLoading('Removing profile photo...')
                        else if (state.isUpdating)
                          _buildLoading('Saving profile changes...')
                        else if (state.status == ProfileStatus.failure)
                          _buildError(
                            state.errorMessage ?? 'Unable to load profile.',
                          )
                        else if (profile != null)
                          _buildProfileContent(profile)
                        else
                          _buildError('Profile information is unavailable.'),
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

  Widget _buildProfileContent(ProfileModel profile) {
    final controlsEnabled = !_handlingPhoto && !_openingEditProfile;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProfileHeader(
          profile: profile,
          onPhotoTap: controlsEnabled ? _openPhotoOptions : null,
        ),

        const SizedBox(height: 24),

        _buildPersonalInformation(profile),

        const SizedBox(height: 20),

        _buildEditButton(controlsEnabled),

        const SizedBox(height: 20),

        _buildPhotoTile(profile, controlsEnabled),
      ],
    );
  }

  Widget _buildPersonalInformation(ProfileModel profile) {
    final memberSince = profile.memberSince == null
        ? 'Unavailable'
        : DateFormat(
            'dd MMM yyyy',
            'en_US',
          ).format(profile.memberSince!.toLocal());

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Personal Information',

            style: TextStyle(
              color: AppColors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 18),

          _informationRow(
            icon: Icons.person_outline_rounded,
            label: 'Display Name',
            value: profile.displayName,
          ),

          _informationRow(
            icon: Icons.email_outlined,
            label: 'Email Address',
            value: profile.email.isEmpty ? 'Unavailable' : profile.email,
          ),

          _informationRow(
            icon: Icons.calendar_month_outlined,
            label: 'Member Since',
            value: memberSince,
          ),

          _informationRow(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Account Type',
            value: 'Digital Wallet',
            showDivider: false,
          ),
        ],
      ),
    );
  }

  Widget _informationRow({
    required IconData icon,
    required String label,
    required String value,
    bool showDivider = true,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.cyan.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppColors.cyan, size: 21),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,

                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      value,

                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (showDivider) const Divider(height: 1, color: AppColors.glassBorder),
      ],
    );
  }

  Widget _buildEditButton(bool enabled) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppGradients.primary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: ElevatedButton.icon(
        onPressed: enabled ? _openEditProfile : null,
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Edit Profile'),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.white,
          shadowColor: Colors.transparent,
          disabledBackgroundColor: AppColors.surfaceLight,
          minimumSize: const Size(double.infinity, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoTile(ProfileModel profile, bool enabled) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.glassBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const Icon(Icons.camera_alt_outlined, color: AppColors.cyan),
        title: Text(
          profile.hasProfileImage
              ? 'Change Profile Photo'
              : 'Add Profile Photo',

          style: const TextStyle(
            color: AppColors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: const Text(
          'Camera, gallery or remove photo',

          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios_rounded,
          color: AppColors.textSecondary,
          size: 16,
        ),
        onTap: enabled ? _openPhotoOptions : null,
      ),
    );
  }

  Widget _buildLoading(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 80),
      child: Column(
        children: [
          const LoadingWidget(),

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

  Widget _buildError(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 50),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.warning,
            size: 48,
          ),

          const SizedBox(height: 18),

          const Text(
            'Unable to Manage Profile',

            style: TextStyle(
              color: AppColors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 12),

          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 18),

          TextButton.icon(
            onPressed: _handlingPhoto ? null : _refreshProfile,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
            style: TextButton.styleFrom(foregroundColor: AppColors.cyan),
          ),
        ],
      ),
    );
  }
}
