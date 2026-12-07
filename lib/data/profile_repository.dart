import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_service.dart';
import 'mappers.dart';
import 'models.dart';
import 'supabase_config.dart';

/// Baca dan simpan profil user di tabel "profiles".
class ProfileRepository {
  ProfileRepository._();

  /// Null kalau user baru dan belum mengisi Basic Info.
  static Future<UserProfile?> fetch() async {
    final row = await supabase
        .from('profiles')
        .select()
        .eq('id', AuthService.userId)
        .maybeSingle();
    return row == null ? null : profileFromRow(row);
  }

  static Future<void> save(UserProfile u) async {
    final row = profileToRow(AuthService.userId, u);
    try {
      await supabase.from('profiles').upsert(row);
    } on PostgrestException catch (e) {
      // Kolom undertone belum ada sebelum migrasi schema.sql dijalankan: simpan tanpa itu.
      // shortcut: undertone tidak tersimpan sampai migrasi dijalankan, upgrade setelah SQL dijalankan.
      final msg = e.message.toLowerCase();
      if (e.code != 'PGRST204' && e.code != '42703' && !msg.contains('undertone')) {
        rethrow;
      }
      await supabase.from('profiles').upsert(Map.of(row)..remove('undertone'));
    }
  }
}
