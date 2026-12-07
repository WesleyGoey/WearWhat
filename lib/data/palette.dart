import 'dart:math';

import 'package:flutter/painting.dart';

import 'models.dart';

// Palet cocok dan warna hindar per undertone. Nama dipakai di prompt AI stylist.
const _palettes = <Undertone, List<(String, Color)>>{
  Undertone.warm: [
    ('terracotta', Color(0xFFC0643A)),
    ('olive', Color(0xFF6B7445)),
    ('mustard', Color(0xFFD4A017)),
    ('warm cream', Color(0xFFF3E3C3)),
    ('camel brown', Color(0xFF8B5E3C)),
    ('rust', Color(0xFFA64B2A)),
    ('forest green', Color(0xFF2F5D3A)),
  ],
  Undertone.cool: [
    ('navy', Color(0xFF1F2A5A)),
    ('emerald', Color(0xFF1B7F5B)),
    ('plum', Color(0xFF6B2D5C)),
    ('slate blue-grey', Color(0xFF6E7F99)),
    ('berry', Color(0xFF9B2C5A)),
    ('teal', Color(0xFF1E6F78)),
    ('clean white', Color(0xFFFAFAFA)),
  ],
  Undertone.neutral: [
    ('navy', Color(0xFF1F2A5A)),
    ('olive', Color(0xFF6B7445)),
    ('camel', Color(0xFFB08B5E)),
    ('burgundy', Color(0xFF6D1F2F)),
    ('denim blue', Color(0xFF3E5C8A)),
    ('blush', Color(0xFFD9A3A0)),
    ('soft grey', Color(0xFF9E9E9E)),
  ],
};

const _avoids = <Undertone, List<(String, Color)>>{
  Undertone.warm: [
    ('icy blue', Color(0xFFA8D8F0)),
    ('cool fuchsia', Color(0xFFD81B8A)),
    ('lavender grey', Color(0xFFB9B5D6)),
    ('electric blue', Color(0xFF1E6BFF)),
  ],
  Undertone.cool: [
    ('mustard', Color(0xFFD4A017)),
    ('bright orange', Color(0xFFE8772E)),
    ('golden yellow', Color(0xFFE6C229)),
    ('khaki', Color(0xFFBDB76B)),
  ],
  Undertone.neutral: [
    ('neon green', Color(0xFF39FF14)),
    ('hot pink', Color(0xFFFF1493)),
    ('bright yellow', Color(0xFFFFE600)),
    ('acid lime', Color(0xFFB5E61D)),
  ],
};

List<Color> paletteFor(Undertone u) => [for (final p in _palettes[u]!) p.$2];

List<String> paletteNames(Undertone u) => [for (final p in _palettes[u]!) p.$1];

List<Color> avoidFor(Undertone u) => [for (final a in _avoids[u]!) a.$2];

List<String> avoidNames(Undertone u) => [for (final a in _avoids[u]!) a.$1];

/// Skor 0..1 seberapa cocok warna [c] dengan undertone [u].
/// Warna netral (hampir tanpa saturasi, sangat gelap atau terang) selalu >= 0.8.
double paletteScore(Color c, Undertone u) {
  final hsl = HSLColor.fromColor(c);
  if (hsl.saturation < 0.15 || hsl.lightness < 0.12 || hsl.lightness > 0.92) {
    return 0.9;
  }
  final toPalette = _nearestDistance(hsl, paletteFor(u));
  final toAvoid = _nearestDistance(hsl, avoidFor(u));
  final total = toPalette + toAvoid;
  if (total == 0) return 0.5;
  // Makin dekat ke palet dan makin jauh dari warna hindar, makin tinggi skornya.
  return (toAvoid / total).clamp(0.0, 1.0);
}

String paletteVerdict(double score) {
  if (score >= 0.7) return 'cocok';
  if (score >= 0.45) return 'lumayan';
  return 'kurang cocok';
}

double _nearestDistance(HSLColor c, List<Color> refs) {
  var best = double.infinity;
  for (final r in refs) {
    final d = _hslDistance(c, HSLColor.fromColor(r));
    if (d < best) best = d;
  }
  return best;
}

// Hue diberi bobot penuh, saturasi normal, dan lightness setengah bobot.
double _hslDistance(HSLColor a, HSLColor b) {
  var dh = (a.hue - b.hue).abs();
  if (dh > 180) dh = 360 - dh;
  final dhN = dh / 180;
  final ds = a.saturation - b.saturation;
  final dl = a.lightness - b.lightness;
  return sqrt(dhN * dhN + ds * ds + dl * dl * 0.5);
}
