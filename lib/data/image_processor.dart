import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Mengecek signature file PNG (`\x89PNG`).
bool isPngBytes(Uint8List bytes) =>
    bytes.length >= 4 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47;

/// Perkecil dan rapikan orientasi EXIF foto sebelum dikirim ke Gemini API.
Uint8List preparePhotoForAi(Uint8List rawBytes, {int maxDimension = 768}) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) return rawBytes;

  final oriented = img.bakeOrientation(decoded);
  final img.Image resized;
  if (oriented.width > maxDimension || oriented.height > maxDimension) {
    if (oriented.width >= oriented.height) {
      resized = img.copyResize(
        oriented,
        width: maxDimension,
        interpolation: img.Interpolation.linear,
      );
    } else {
      resized = img.copyResize(
        oriented,
        height: maxDimension,
        interpolation: img.Interpolation.linear,
      );
    }
  } else {
    resized = oriented;
  }

  return Uint8List.fromList(img.encodeJpg(resized, quality: 82));
}

/// Wrapper isolate-safe untuk `compute(preparePhotoForAiTask, bytes)`.
Uint8List preparePhotoForAiTask(Uint8List rawBytes) =>
    preparePhotoForAi(rawBytes);

/// Potong foto asli mengikuti bounding box `[ymin, xmin, ymax, xmax]` (0..1000)
/// dari Gemini Vision dengan sedikit padding, sebagai fallback gratis saat image-gen 429.
Uint8List? cropByBox2d(
  Uint8List rawBytes,
  List<int> box2d, {
  int maxDimension = 768,
}) {
  if (box2d.length != 4) return null;
  final ymin = box2d[0].clamp(0, 1000);
  final xmin = box2d[1].clamp(0, 1000);
  final ymax = box2d[2].clamp(0, 1000);
  final xmax = box2d[3].clamp(0, 1000);
  if (ymin >= ymax || xmin >= xmax) return null;

  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) return null;
  final oriented = img.bakeOrientation(decoded);
  final w = oriented.width;
  final h = oriented.height;
  if (w < 24 || h < 24) return null;

  final boxW = ((xmax - xmin) / 1000.0) * w;
  final boxH = ((ymax - ymin) / 1000.0) * h;
  final padX = (boxW * 0.04).round();
  final padY = (boxH * 0.04).round();

  final left = ((xmin / 1000.0) * w - padX).round().clamp(0, w - 1);
  final top = ((ymin / 1000.0) * h - padY).round().clamp(0, h - 1);
  final right = ((xmax / 1000.0) * w + padX).round().clamp(left + 1, w);
  final bottom = ((ymax / 1000.0) * h + padY).round().clamp(top + 1, h);

  final cropW = right - left;
  final cropH = bottom - top;
  if (cropW < 24 || cropH < 24) return null;

  var cropped = img.copyCrop(
    oriented,
    x: left,
    y: top,
    width: cropW,
    height: cropH,
  );
  if (cropped.width > maxDimension || cropped.height > maxDimension) {
    if (cropped.width >= cropped.height) {
      cropped = img.copyResize(
        cropped,
        width: maxDimension,
        interpolation: img.Interpolation.linear,
      );
    } else {
      cropped = img.copyResize(
        cropped,
        height: maxDimension,
        interpolation: img.Interpolation.linear,
      );
    }
  }
  return Uint8List.fromList(img.encodeJpg(cropped, quality: 86));
}

/// Wrapper isolate-safe untuk `compute(cropByBox2dTask, ...)`.
Uint8List? cropByBox2dTask(({Uint8List bytes, List<int> box2d}) arg) =>
    cropByBox2d(arg.bytes, arg.box2d);
