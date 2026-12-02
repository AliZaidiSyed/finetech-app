import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../../../core/supabase_setup/supabase_initializer.dart';

class ProfilePhotoException implements Exception {
  final String message;

  const ProfilePhotoException(this.message);

  @override
  String toString() => message;
}

Uint8List _prepareProfileImage(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);

  if (decoded == null) {
    throw const FormatException('Unsupported image.');
  }

  final oriented = img.bakeOrientation(decoded);

  img.Image resized = oriented;

  if (oriented.width > 512 || oriented.height > 512) {
    resized = oriented.width >= oriented.height
        ? img.copyResize(oriented, width: 512)
        : img.copyResize(oriented, height: 512);
  }

  return img.encodeJpg(resized, quality: 85);
}

class ProfilePhotoService {
  final Dio _dio;
  final FirebaseAuth _auth;
  final String _publishableKey;

  static const int maxSelectedBytes = 8 * 1024 * 1024;

  static const int maxUploadBytes = 1024 * 1024;

  ProfilePhotoService(this._dio, this._auth, this._publishableKey);

  String get _endpoint =>
      '${SupabaseInitializer.supabaseUrl}'
      '/functions/v1/finetech-profile-photo';

  User _requireUser(String userId) {
    final user = _auth.currentUser;

    if (user == null || userId.isEmpty || user.uid != userId) {
      throw const ProfilePhotoException('Please login again.');
    }

    return user;
  }

  Future<String> uploadPhoto({
    required String userId,
    required Uint8List bytes,
  }) async {
    _requireUser(userId);

    if (bytes.isEmpty || bytes.length > maxSelectedBytes) {
      throw const ProfilePhotoException(
        'Please select an image smaller than 8 MB.',
      );
    }

    late final Uint8List compressed;

    try {
      compressed = await compute(_prepareProfileImage, bytes);
    } catch (_) {
      throw const ProfilePhotoException(
        'Unable to process this image. '
        'Please select a JPG or PNG photo.',
      );
    }

    _requireUser(userId);

    if (compressed.isEmpty || compressed.length > maxUploadBytes) {
      throw const ProfilePhotoException(
        'Unable to compress the selected image.',
      );
    }

    return _sendPhotoRequest(
      userId: userId,
      action: 'upload',
      bytes: compressed,
    );
  }

  Future<String> removePhoto({required String userId}) {
    return _sendPhotoRequest(userId: userId, action: 'remove');
  }

  Future<String> _sendPhotoRequest({
    required String userId,
    required String action,
    Uint8List? bytes,
  }) async {
    try {
      final user = _requireUser(userId);

      final token = await user.getIdToken(true);

      _requireUser(userId);

      if (token == null || token.isEmpty) {
        throw const ProfilePhotoException('Your session has expired.');
      }

      final response = await _dio.post<dynamic>(
        _endpoint,

        queryParameters: {'action': action},
        data: bytes == null ? null : Stream<List<int>>.fromIterable([bytes]),
        options: Options(
          followRedirects: false,
          responseType: ResponseType.json,
          headers: {
            'Authorization': 'Bearer $token',
            'apikey': _publishableKey,
            'Accept': 'application/json',

            if (bytes != null) ...{
              'Content-Type': 'image/jpeg',
              'Content-Length': bytes.length,
            },
          },
        ),
      );

      _requireUser(userId);

      final data = response.data;

      if (data is! Map ||
          data['success'] != true ||
          data['photoPath'] is! String) {
        throw const ProfilePhotoException(
          'Unable to confirm profile photo changes.',
        );
      }

      final path = data['photoPath'] as String;

      if (action == 'remove' && path.isNotEmpty) {
        throw const ProfilePhotoException('Unable to confirm photo removal.');
      }

      if (action == 'upload') {
        final segments = path.split('/');

        if (segments.length != 2 ||
            segments.first != userId ||
            !RegExp(r'^[A-Za-z0-9_-]{1,100}\.jpg$').hasMatch(segments.last)) {
          throw const ProfilePhotoException('Invalid profile photo response.');
        }
      }

      return path;
    } on ProfilePhotoException {
      rethrow;
    } on FirebaseAuthException {
      throw const ProfilePhotoException(
        'Unable to verify your login. '
        'Please login again.',
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    } catch (_) {
      throw const ProfilePhotoException(
        'Unable to confirm photo changes. '
        'Please refresh your profile.',
      );
    }
  }

  ProfilePhotoException _handleDioError(DioException error) {
    switch (error.response?.statusCode) {
      case 401:
        return const ProfilePhotoException(
          'Your session has expired. Please login again.',
        );

      case 403:
        return const ProfilePhotoException(
          'You cannot modify this profile photo.',
        );

      case 404:
        return const ProfilePhotoException(
          'Profile or photo service not found.',
        );

      case 409:
        return const ProfilePhotoException(
          'Profile changed. Please refresh and try again.',
        );

      case 413:
        return const ProfilePhotoException('The selected image is too large.');

      case 415:
      case 422:
        return const ProfilePhotoException(
          'Invalid image. Please select another photo.',
        );

      case 429:
        return const ProfilePhotoException(
          'Please wait a few seconds before uploading again.',
        );

      case 500:
      case 502:
      case 503:
      case 504:
        return const ProfilePhotoException(
          'Unable to confirm photo changes. '
          'Please refresh your profile.',
        );
    }

    return const ProfilePhotoException(
      'Please check your internet connection '
      'and refresh your profile.',
    );
  }
}
