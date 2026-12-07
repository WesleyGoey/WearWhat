import 'dart:js_interop';

import 'package:flutter/foundation.dart';

import 'models.dart';

/// Fungsi di web/clothes_cutout.js.
@JS('cutoutClothes')
external JSPromise<JSUint8Array?> _cutoutClothes(
  JSUint8Array bytes,
  JSString labels,
);

/// PNG transparan berisi baju saja, atau null kalau tidak ketemu / gagal.
Future<Uint8List?> cutoutGarment(
  Uint8List photo,
  ClothingCategory category, {
  required bool worn,
}) async {
  final labels = switch (category) {
    ClothingCategory.top => 'Upper-clothes,Dress',
    ClothingCategory.outer => 'Upper-clothes',
    ClothingCategory.bottom => 'Pants,Skirt',
    ClothingCategory.shoes => 'Left-shoe,Right-shoe',
    ClothingCategory.hat => 'Hat',
    ClothingCategory.accessory => 'Bag,Sunglasses,Belt,Scarf',
  };
  try {
    // Pemakaian pertama mengunduh model, jadi batas waktunya longgar.
    final result = await _cutoutClothes(
      photo.toJS,
      labels.toJS,
    ).toDart.timeout(const Duration(seconds: 90));
    return result?.toDart;
  } catch (e) {
    debugPrint('Cutout failed: $e');
    return null;
  }
}
