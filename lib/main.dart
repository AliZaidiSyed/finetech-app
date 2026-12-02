import 'package:flutter/material.dart';

import 'app.dart';

import 'core/firebase_setup/firebase_initializer.dart';
import 'core/supabase_setup/supabase_initializer.dart';
import 'core/di/injection.dart';

import 'features/profile/services/profile_photo_recovery.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await FirebaseInitializer.initialize();

  await SupabaseInitializer.initialize();

  setupDependencies();

  await ProfilePhotoRecovery.checkAtStartup();

  runApp(const FineTechApp());
}
