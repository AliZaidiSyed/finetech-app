import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/profile_model.dart';
import '../repository/profile_repository.dart';

import 'profile_state.dart';

class ProfileCubit extends Cubit<ProfileState> {
  final ProfileRepository _repository;

  String? _activeUserId;

  int _requestVersion = 0;

  bool _isClosing = false;

  late final StreamSubscription<String?> _authSubscription;

  ProfileCubit(this._repository) : super(const ProfileState()) {
    _authSubscription = _repository.authUserIds.listen(
      _onAuthChanged,
      onError: (Object _) {
        _clearSession();
      },
    );
  }

  void _onAuthChanged(String? userId) {
    if (isClosed || _isClosing) return;

    if (_activeUserId != null && userId != _activeUserId) {
      _clearSession();
    }
  }

  void _clearSession() {
    if (isClosed || _isClosing) return;

    _requestVersion++;
    _activeUserId = null;

    emit(
      const ProfileState(
        status: ProfileStatus.failure,
        errorMessage: 'Your session has changed. Please login again.',
      ),
    );
  }

  bool ownsSession(String userId) =>
      !isClosed &&
      !_isClosing &&
      userId.isNotEmpty &&
      _activeUserId == userId &&
      _repository.currentUserId == userId;

  bool _canApplyResponse(int version, String userId) =>
      ownsSession(userId) && version == _requestVersion;

  Future<void> loadProfile(String userId) async {
    if (isClosed || _isClosing) return;

    if (userId.isEmpty || _repository.currentUserId != userId) {
      _clearSession();
      return;
    }

    if (state.isBusy && _activeUserId == userId) {
      return;
    }

    final version = ++_requestVersion;

    _activeUserId = userId;

    emit(const ProfileState(status: ProfileStatus.loading));

    try {
      final profile = await _repository.getOrCreateProfile(userId);

      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(ProfileState(status: ProfileStatus.success, profile: profile));
    } on ProfileException catch (e) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        ProfileState(status: ProfileStatus.failure, errorMessage: e.message),
      );
    } catch (_) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        const ProfileState(
          status: ProfileStatus.failure,
          errorMessage: 'Unable to load your profile.',
        ),
      );
    }
  }

  Future<bool> updateDisplayName(String displayName) async {
    if (isClosed || _isClosing || !state.canEditProfile) {
      return false;
    }

    late final String validName;

    try {
      validName = ProfileRepository.validateDisplayName(displayName);
    } on ProfileException catch (e) {
      emit(state.copyWith(errorMessage: e.message));

      return false;
    }

    return _performUpdate(
      status: ProfileStatus.updating,
      operation: (userId) =>
          _repository.updateDisplayName(userId: userId, displayName: validName),
    );
  }

  Future<bool> uploadProfilePhoto(Uint8List bytes) async {
    if (isClosed || _isClosing || !state.canChangePhoto) {
      return false;
    }

    return _performUpdate(
      status: ProfileStatus.uploadingPhoto,
      operation: (userId) =>
          _repository.uploadProfilePhoto(userId: userId, bytes: bytes),
    );
  }

  Future<bool> removeProfilePhoto() async {
    if (isClosed || _isClosing || !state.canRemovePhoto) {
      return false;
    }

    return _performUpdate(
      status: ProfileStatus.removingPhoto,
      operation: (userId) => _repository.removeProfilePhoto(userId: userId),
    );
  }

  Future<bool> _performUpdate({
    required ProfileStatus status,
    required Future<ProfileModel> Function(String userId) operation,
  }) async {
    if (isClosed || _isClosing || state.isBusy || !state.hasProfile) {
      return false;
    }

    final userId = _activeUserId;

    if (userId == null || !ownsSession(userId)) {
      _clearSession();
      return false;
    }

    final version = ++_requestVersion;

    emit(state.copyWith(status: status));

    try {
      final updatedProfile = await operation(userId);

      if (!_canApplyResponse(version, userId)) {
        return false;
      }

      emit(
        ProfileState(status: ProfileStatus.success, profile: updatedProfile),
      );

      return true;
    } on ProfileException catch (e) {
      if (!_canApplyResponse(version, userId)) {
        return false;
      }

      emit(
        ProfileState(status: ProfileStatus.failure, errorMessage: e.message),
      );

      return false;
    } catch (_) {
      if (!_canApplyResponse(version, userId)) {
        return false;
      }

      emit(
        const ProfileState(
          status: ProfileStatus.failure,
          errorMessage:
              'Unable to confirm profile changes. '
              'Please refresh your profile.',
        ),
      );

      return false;
    }
  }

  Future<void> refreshProfile() async {
    if (isClosed || _isClosing || state.isBusy) {
      return;
    }

    final userId = _activeUserId;

    if (userId == null || !ownsSession(userId)) {
      _clearSession();
      return;
    }

    await loadProfile(userId);
  }

  @override
  Future<void> close() async {
    _isClosing = true;

    _requestVersion++;
    _activeUserId = null;

    await _authSubscription.cancel();

    return super.close();
  }
}
