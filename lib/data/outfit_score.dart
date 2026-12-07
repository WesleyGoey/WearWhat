import 'package:flutter/painting.dart';

import 'models.dart';
import 'palette.dart';

class OutfitScore {
  const OutfitScore(this.percent, this.notes);

  /// 0..100.
  final int percent;

  /// Short English reasons, at most one per component.
  final List<String> notes;
}

/// Palette 50%, colour harmony 30%, pattern 20%.
OutfitScore scoreOutfit(List<ClothingItem> items, Undertone undertone) {
  if (items.isEmpty) return const OutfitScore(0, []);
  final notes = <String>[];

  // Palette: average fit; name the worst item when it is clearly off-palette.
  var palette = 0.0;
  var worst = items.first;
  var worstScore = double.infinity;
  for (final it in items) {
    final s = paletteScore(it.color, undertone);
    palette += s;
    if (s < worstScore) {
      worstScore = s;
      worst = it;
    }
  }
  palette /= items.length;
  if (worstScore < 0.45) {
    final name = _hueName(worst.color);
    notes.add(
      name == null
          ? 'One item is off your colour palette.'
          : '$name is off your ${undertone.name} palette.',
    );
  }

  // Harmony: bold colours compete when there are too many.
  final bold = items.where((it) => _isBold(it.color)).length;
  final harmony = bold <= 1 ? 1.0 : (bold == 2 ? 0.7 : 0.4);
  if (bold == 1) {
    notes.add('Only one bold colour — easy to wear.');
  } else if (bold == 2) {
    notes.add('Two bold colours compete — keep one.');
  } else if (bold >= 3) {
    notes.add('$bold bold colours is too busy — keep one or two.');
  }

  // Pattern: patterned pieces compete with each other.
  final patterned = items
      .where((it) => it.pattern != ClothingPattern.solid)
      .length;
  final patternScore = patterned <= 1 ? 1.0 : (patterned == 2 ? 0.6 : 0.3);
  if (patterned == 2) {
    notes.add('Two patterns compete — keep one.');
  } else if (patterned >= 3) {
    notes.add('$patterned patterns compete — keep one.');
  }

  final total = palette * 0.5 + harmony * 0.3 + patternScore * 0.2;
  return OutfitScore((total * 100).round().clamp(0, 100), notes);
}

// Bold = clearly saturated, not too dark or too light.
bool _isBold(Color c) {
  final hsl = HSLColor.fromColor(c);
  return hsl.saturation > 0.5 && hsl.lightness >= 0.15 && hsl.lightness <= 0.9;
}

/// Broad hue name for a colour; null for near-neutrals.
String? _hueName(Color c) {
  final hsl = HSLColor.fromColor(c);
  if (hsl.saturation < 0.15) return null;
  final h = hsl.hue;
  if (h < 15 || h >= 345) return 'Red';
  if (h < 45) return 'Orange';
  if (h < 70) return 'Yellow';
  if (h < 160) return 'Green';
  if (h < 200) return 'Teal';
  if (h < 260) return 'Blue';
  if (h < 300) return 'Purple';
  return 'Pink';
}
