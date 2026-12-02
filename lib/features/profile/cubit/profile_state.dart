import 'package:equatable/equatable.dart';

import '../models/profile_model.dart';

enum ProfileStatus {
  initial,
  loading,
  updating,
  uploadingPhoto,
  removingPhoto,
  success,
  failure,
}

class ProfileState extends Equatable {
  final ProfileStatus status;
  final ProfileModel? profile;
  final String? errorMessage;

  const ProfileState({
    this.status = ProfileStatus.initial,
    this.profile,
    this.errorMessage,
  });

  bool get isLoading => status == ProfileStatus.loading;

  bool get isUpdating => status == ProfileStatus.updating;

  bool get isUploadingPhoto => status == ProfileStatus.uploadingPhoto;

  bool get isRemovingPhoto => status == ProfileStatus.removingPhoto;

  bool get isBusy =>
      isLoading || isUpdating || isUploadingPhoto || isRemovingPhoto;

  bool get hasProfile => profile != null;

  bool get isInitialLoading => isLoading && !hasProfile;

  bool get canEditProfile => status == ProfileStatus.success && profile != null;

  bool get canChangePhoto => canEditProfile;

  bool get canRemovePhoto => canChangePhoto && hasProfileImage;

  bool get hasError => errorMessage != null;

  String get displayName => profile?.displayName ?? '';

  String get email => profile?.email ?? '';

  bool get isEmailVerified => profile?.isEmailVerified ?? false;

  bool get hasProfileImage => profile?.hasProfileImage ?? false;

  ProfileState copyWith({
    ProfileStatus? status,
    ProfileModel? profile,
    bool clearProfile = false,
    String? errorMessage,
  }) {
    return ProfileState(
      status: status ?? this.status,
      profile: clearProfile ? null : profile ?? this.profile,
      errorMessage: errorMessage,
    );
  }

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [status, profile, errorMessage];
}
