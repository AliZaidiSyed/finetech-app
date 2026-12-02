import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseInitializer {
  SupabaseInitializer._();

  static const String supabaseUrl = 'https://zhpasjwmepagkzveumwj.supabase.co';

  static const String supabasePublishableKey =
      'sb_publishable_FUuRmZ7xHb83J6YTO8jvYw_8ZkrczGF';

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
      debug: false,
    );
  }
}
