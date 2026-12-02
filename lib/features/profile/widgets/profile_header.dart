import 'package:flutter/material.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';
import '../../../core/supabase_setup/supabase_storage_service.dart';

import '../models/profile_model.dart';

class ProfileHeader extends StatelessWidget {
  final ProfileModel profile;

  final VoidCallback? onPhotoTap;

  const ProfileHeader({super.key, required this.profile, this.onPhotoTap});

  Widget _buildInitials() {
    return Container(
      color: AppColors.surfaceLight,
      alignment: Alignment.center,
      child: Text(
        profile.initials,

        style: const TextStyle(
          color: AppColors.white,
          fontSize: 30,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildPhoto() {
    if (!profile.hasProfileImage) {
      return _buildInitials();
    }

    final url = getIt<SupabaseStorageService>().getProfileImageUrl(
      profile.photoPath,
    );

    return Image.network(
      url,

      key: ValueKey(profile.photoPath),
      width: 100,
      height: 100,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) {
        return _buildInitials();
      },
      loadingBuilder: (context, child, progress) {
        if (progress == null) {
          return child;
        }

        return _buildInitials();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final verificationColor = profile.isEmailVerified
        ? AppColors.success
        : AppColors.warning;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 112,
            height: 112,
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      gradient: AppGradients.primary,
                      shape: BoxShape.circle,
                    ),
                    child: ClipOval(child: _buildPhoto()),
                  ),
                ),

                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Material(
                    color: AppColors.cyan,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Change profile photo',
                      onPressed: onPhotoTap,
                      icon: const Icon(
                        Icons.camera_alt_rounded,
                        color: AppColors.background,
                        size: 21,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          Text(
            profile.displayName,

            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            profile.email.isEmpty ? 'No email available' : profile.email,

            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: verificationColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: verificationColor.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  profile.isEmailVerified
                      ? Icons.verified_user_outlined
                      : Icons.info_outline_rounded,

                  color: verificationColor,
                  size: 16,
                ),

                const SizedBox(width: 8),

                Flexible(
                  child: Text(
                    profile.verificationStatus,

                    style: TextStyle(
                      color: verificationColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
