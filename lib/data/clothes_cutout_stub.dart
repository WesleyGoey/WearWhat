
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'models.dart';

const _channel = MethodChannel('wearwhat/cutout');

/// iPhone (iOS 17+): potong objek lewat Apple Vision. Android dan iOS lama: null,
/// pemanggil memakai potongan kotak.
/// shortcut: Vision mengangkat SELURUH objek, jadi baju yang sedang dipakai
/// membawa orangnya; pakai hanya untuk baju datar. Android butuh model sendiri.
Future<Uint8List?> cutoutGarment(
  Uint8List photo,
  ClothingCategory category, {
  required bool worn,
}) async {
  if (worn || defaultTargetPlatform != TargetPlatform.iOS) return null;
  try {
    return await _channel.invokeMethod<Uint8List>('cutout', photo);
  } on PlatformException catch (e) {
    debugPrint('Cutout failed: $e');
    return null;
  } on MissingPluginException {
    return null;
  }
}
