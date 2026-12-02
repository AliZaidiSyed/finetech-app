import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseStorageService {
  final SupabaseClient _supabaseClient;

  SupabaseStorageService(this._supabaseClient);

  static const String profileImagesBucket = 'profile_images';

  static const String transactionReceiptsBucket = 'transaction_receipts';

  StorageFileApi get profileImages =>
      _supabaseClient.storage.from(profileImagesBucket);

  String getProfileImageUrl(String filePath) =>
      profileImages.getPublicUrl(filePath);
}
