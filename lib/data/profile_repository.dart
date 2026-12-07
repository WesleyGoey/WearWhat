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
      // Columns added by later migrations may be missing on an old DB: save without them.
      // shortcut: undertone/height/weight are dropped together, upgrade once schema.sql has run.
      final msg = e.message.toLowerCase();
      final missing = e.code == 'PGRST204' ||
          e.code == '42703' ||
          msg.contains('undertone') ||
          msg.contains('height_cm') ||
          msg.contains('weight_kg');
      if (!missing) rethrow;
      await supabase
          .from('profiles')
          .upsert(row..remove('undertone')..remove('height_cm')..remove('weight_kg'));
    }
  }
}
