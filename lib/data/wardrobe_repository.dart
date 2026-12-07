import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_service.dart';
import 'image_processor.dart';
import 'mappers.dart';
import 'models.dart';
import 'supabase_config.dart';

/// Baju di tabel "clothing_items" dan fotonya di bucket Storage "clothes".
class WardrobeRepository {
  WardrobeRepository._();

  // shortcut: link foto berlaku 7 hari; kalau app dibuka lebih lama dari itu,
  // foto baru muncul lagi setelah app dibuka ulang.
  static const _urlSeconds = 60 * 60 * 24 * 7;

  static StorageFileApi get _bucket =>
      supabase.storage.from(SupabaseConfig.clothesBucket);

  /// Semua baju milik user, terbaru di atas, lengkap dengan link fotonya.
  static Future<List<ClothingItem>> fetchAll() async {
    final rows = await supabase
        .from('clothing_items')
        .select()
        .order('created_at', ascending: false);
    final items = [for (final r in rows) itemFromRow(r)];
    final paths = [
      for (final i in items)
        if (i.photoPath != null) i.photoPath!,
    ];
    if (paths.isNotEmpty) {
      final urls = await _bucket.createSignedUrlsResult(paths, _urlSeconds);
      final byPath = {
        for (final u in urls)
          if (u is SignedUrlSuccess) u.path: u.signedUrl,
      };
      for (final i in items) {
        i.photoUrl = byPath[i.photoPath];
      }
    }
    return items;
  }

  static bool _isMissingColumnError(PostgrestException e) {
    final msg = e.message.toLowerCase();
    return e.code == 'PGRST204' ||
        e.code == '42703' ||
        msg.contains('subtype') ||
        msg.contains('pattern') ||
        msg.contains('style_tags') ||
        msg.contains('name');
  }

  /// Upload foto 2D PNG (atau JPEG) dulu (kalau ada), lalu simpan barisnya.
  static Future<void> add(ClothingItem item, {Uint8List? photo}) async {
    if (photo != null) {
      final isPng = isPngBytes(photo);
      final ext = isPng ? 'png' : 'jpg';
      final contentType = isPng ? 'image/png' : 'image/jpeg';
      final path = '${AuthService.userId}/${item.id}.$ext';
      await _bucket.uploadBinary(
        path,
        photo,
        fileOptions: FileOptions(contentType: contentType, upsert: true),
      );
      item.photoPath = path;
      item.photoUrl = await _bucket.createSignedUrl(path, _urlSeconds);
    }
    try {
      await supabase.from('clothing_items').insert(itemToRow(item));
    } on PostgrestException catch (e) {
      if (!_isMissingColumnError(e)) rethrow;
      await supabase.from('clothing_items').insert(itemToLegacyRow(item));
    }
  }

  /// Simpan perubahan worn, cooldown, dan lainnya untuk beberapa baju sekaligus.
  static Future<void> saveAll(List<ClothingItem> items) async {
    try {
      await supabase
          .from('clothing_items')
          .upsert([for (final i in items) itemToRow(i)]);
    } on PostgrestException catch (e) {
      if (!_isMissingColumnError(e)) rethrow;
      await supabase
          .from('clothing_items')
          .upsert([for (final i in items) itemToLegacyRow(i)]);
    }
  }
}
