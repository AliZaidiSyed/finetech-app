import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

class ProfilePhotoRecovery {
  ProfilePhotoRecovery._();

  static bool _interruptedSelection = false;

  static Future<void> checkAtStartup() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    try {
      final response = await ImagePicker().retrieveLostData();

      _interruptedSelection = !response.isEmpty;
    } catch (_) {
      _interruptedSelection = true;
    }
  }

  static bool takeInterruptedSelection() {
    final interrupted = _interruptedSelection;

    _interruptedSelection = false;

    return interrupted;
  }
}
