import 'dart:math';

import 'package:flutter/painting.dart';

import 'models.dart';
import 'palette.dart';

/// Hasil analisis gaya dari isi lemari. Dihitung ulang setiap kali layar dibuka.
class StyleProfile {
  const StyleProfile({
    required this.archetypes,
    required this.dominantColors,
    required this.paletteFit,
    required this.itemCount,
    required this.gap,
    required this.experiment,
  });

  /// Semua arketipe, urut persen turun. Jumlah persen = 100 bila ada data.
  final List<ArchetypeShare> archetypes;

  /// Maks 5 warna dominan.
  final List<Color> dominantColors;

  /// Rata-rata [paletteScore] 0..1 terhadap undertone user.
  final double paletteFit;

  final int itemCount;

  /// Arketipe yang perlu ditambah. Null bila lemari kosong.
  final String? gap;

  /// Saran eksperimen mingguan.
  final String experiment;
}

class ArchetypeShare {
  const ArchetypeShare(this.name, this.percent);

  final String name;
  final int percent;
}

// Urutan ini juga dipakai sebagai "kedekatan" saat mencari celah gaya.
const _archetypeOrder = [
  'Minimalist',
  'Classic',
  'Casual',
  'Sporty',
  'Streetwear',
  'Creative',
];

// Kunci tag sudah dinormalisasi: huruf kecil tanpa spasi, _ atau -.
const _tagArchetype = <String, String>{
  'minimalist': 'Minimalist',
  'minimal': 'Minimalist',
  'basic': 'Minimalist',
  'simple': 'Minimalist',
  'clean': 'Minimalist',
  'classic': 'Classic',
  'formal': 'Classic',
  'smartcasual': 'Classic',
  'smart': 'Classic',
  'business': 'Classic',
  'office': 'Classic',
  'elegant': 'Classic',
  'preppy': 'Classic',
  'casual': 'Casual',
  'everyday': 'Casual',
  'relaxed': 'Casual',
  'comfy': 'Casual',
  'sporty': 'Sporty',
  'sport': 'Sporty',
  'athleisure': 'Sporty',
  'activewear': 'Sporty',
  'athletic': 'Sporty',
  'streetwear': 'Streetwear',
  'street': 'Streetwear',
  'urban': 'Streetwear',
  'creative': 'Creative',
  'edgy': 'Creative',
  'bold': 'Creative',
  'artsy': 'Creative',
  'vintage': 'Creative',
  'retro': 'Creative',
  'boho': 'Creative',
  'statement': 'Creative',
};

// Dipakai bila tag AI tidak cocok sama sekali.
const _subtypeArchetype = <ClothingSubtype, String>{
  ClothingSubtype.hoodie: 'Streetwear',
  ClothingSubtype.sneakers: 'Streetwear',
  ClothingSubtype.cap: 'Streetwear',
  ClothingSubtype.bucketHat: 'Streetwear',
  ClothingSubtype.blazer: 'Classic',
  ClothingSubtype.loafers: 'Classic',
  ClothingSubtype.shirt: 'Classic',
  ClothingSubtype.blouse: 'Classic',
};

StyleProfile analyzeStyle(List<ClothingItem> items, Undertone undertone) {
  if (items.isEmpty) {
    return StyleProfile(
      archetypes: [for (final a in _archetypeOrder) ArchetypeShare(a, 0)],
      dominantColors: const [],
      paletteFit: 0,
      itemCount: 0,
      gap: null,
      experiment: 'Add a few pieces to your wardrobe first, then we can read your style.',
    );
  }

  // Bagi rata satu item ke arketipe yang cocok.
  final weights = {for (final a in _archetypeOrder) a: 0.0};
  for (final item in items) {
    final matches = _archetypesOf(item);
    for (final a in matches) {
      weights[a] = weights[a]! + 1 / matches.length;
    }
  }
  final percents = _roundToHundred([
    for (final a in _archetypeOrder) weights[a]! * 100 / items.length,
  ]);
  final archetypes =
      [
        for (var i = 0; i < _archetypeOrder.length; i++)
          ArchetypeShare(_archetypeOrder[i], percents[i]),
      ]..sort(
        (a, b) => a.percent != b.percent
            ? b.percent - a.percent
            : _archetypeOrder.indexOf(a.name) - _archetypeOrder.indexOf(b.name),
      );

  final gap = _gapOf(archetypes);
  final fit =
      [for (final i in items) paletteScore(i.color, undertone)]
          .reduce((a, b) => a + b) /
      items.length;

  return StyleProfile(
    archetypes: archetypes,
    dominantColors: _dominantColors(items),
    paletteFit: fit,
    itemCount: items.length,
    gap: gap,
    experiment: _experimentFor(items, gap),
  );
}

Set<String> _archetypesOf(ClothingItem item) {
  final fromTags = {
    for (final t in item.styleTags)
      ?_tagArchetype[t.toLowerCase().replaceAll(RegExp(r'[\s_-]'), '')],
  };
  if (fromTags.isNotEmpty) return fromTags;

  final bySubtype = _subtypeArchetype[item.subtype];
  if (bySubtype != null) return {bySubtype};

  if (item.pattern == ClothingPattern.graphic ||
      item.pattern == ClothingPattern.plaid) {
    return {'Creative'};
  }
  final hsl = HSLColor.fromColor(item.color);
  if (hsl.saturation >= 0.7 && hsl.lightness >= 0.25 && hsl.lightness <= 0.75) {
    return {'Creative'};
  }
  return {'Casual'};
}

/// Persen bulat yang jumlahnya tepat 100 (metode largest remainder).
List<int> _roundToHundred(List<double> raw) {
  final floors = [for (final r in raw) r.floor()];
  var remaining = 100 - floors.reduce((a, b) => a + b);
  final byFraction = List.generate(raw.length, (i) => i)
    ..sort(
      (a, b) => (raw[b] - raw[b].floor()).compareTo(raw[a] - raw[a].floor()),
    );
  for (final i in byFraction) {
    if (remaining <= 0) break;
    floors[i]++;
    remaining--;
  }
  return floors;
}

/// Arketipe yang paling lemah tapi masih ada; bila hanya 1-2, yang terdekat belum ada.
String? _gapOf(List<ArchetypeShare> archetypes) {
  final present = archetypes.where((a) => a.percent > 0).toList();
  if (present.isEmpty) return null;
  if (present.length > 2) {
    return present.reduce((a, b) => a.percent <= b.percent ? a : b).name;
  }
  final presentIdx = [for (final p in present) _archetypeOrder.indexOf(p.name)];
  String? best;
  var bestDist = 1 << 30;
  for (var i = 0; i < _archetypeOrder.length; i++) {
    if (presentIdx.contains(i)) continue;
    final dist = presentIdx
        .map((p) => min((p - i).abs(), _archetypeOrder.length - (p - i).abs()))
        .reduce((a, b) => min(a, b));
    if (dist < bestDist) {
      bestDist = dist;
      best = _archetypeOrder[i];
    }
  }
  return best;
}

String _experimentFor(List<ClothingItem> items, String? gap) {
  if (gap == null) {
    return 'Add a few pieces to your wardrobe first, then we can read your style.';
  }
  final tops = items.where((i) => i.category == ClothingCategory.top);
  if (tops.isEmpty) {
    return 'This week, build one outfit with a $gap piece, a style you own less of.';
  }
  final mostWorn = tops.reduce((a, b) => a.worn >= b.worn ? a : b);
  return 'This week, pair your most-worn top (${mostWorn.displayName}) with one '
      '$gap piece, a style you own less of.';
}

/// Kelompokkan warna mirip dengan kuantisasi HSL kasar, ambil 5 terbanyak.
List<Color> _dominantColors(List<ClothingItem> items) {
  final groups = <String, List<Color>>{};
  for (final item in items) {
    groups.putIfAbsent(_colorKey(item.color), () => []).add(item.color);
  }
  final keys = groups.keys.toList()
    ..sort((a, b) {
      final byCount = groups[b]!.length.compareTo(groups[a]!.length);
      return byCount != 0 ? byCount : a.compareTo(b);
    });
  return [for (final k in keys.take(5)) groups[k]!.first];
}

String _colorKey(Color c) {
  final hsl = HSLColor.fromColor(c);
  final light = (hsl.lightness * 4).floor().clamp(0, 4);
  if (hsl.saturation < 0.15) return 'n$light';
  final hue = (hsl.hue / 30).floor() % 12;
  return 'c$hue-$light';
}
