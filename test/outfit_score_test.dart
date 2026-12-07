import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wearwhat/data/models.dart';
import 'package:wearwhat/data/outfit_score.dart';

ClothingItem _item(
  String id,
  Color color, {
  ClothingPattern pattern = ClothingPattern.solid,
  ClothingCategory category = ClothingCategory.top,
}) => ClothingItem(
  id: id,
  category: category,
  color: color,
  pattern: pattern,
);

void main() {
  test('empty outfit scores 0 with no notes', () {
    final s = scoreOutfit([], Undertone.neutral);
    expect(s.percent, 0);
    expect(s.notes, isEmpty);
  });

  test('neutral set (black, white, grey) scores at least 80', () {
    final s = scoreOutfit([
      _item('a', const Color(0xFF000000)),
      _item('b', const Color(0xFFFFFFFF), category: ClothingCategory.bottom),
      _item('c', const Color(0xFF808080), category: ClothingCategory.shoes),
    ], Undertone.neutral);
    expect(s.percent, greaterThanOrEqualTo(80));
  });

  test('three neon patterned items score below 60 and explain why', () {
    final s = scoreOutfit([
      _item('a', const Color(0xFF39FF14), pattern: ClothingPattern.striped),
      _item(
        'b',
        const Color(0xFFFF1493),
        pattern: ClothingPattern.graphic,
        category: ClothingCategory.bottom,
      ),
      _item(
        'c',
        const Color(0xFFFFE600),
        pattern: ClothingPattern.plaid,
        category: ClothingCategory.shoes,
      ),
    ], Undertone.neutral);
    expect(s.percent, lessThan(60));
    expect(s.notes, isNotEmpty);
    expect(s.notes.length, lessThanOrEqualTo(3));
  });

  test('score always stays within 0..100', () {
    final rng = Random(7);
    const undertones = Undertone.values;
    for (var i = 0; i < 300; i++) {
      final n = 1 + rng.nextInt(6);
      final items = [
        for (var j = 0; j < n; j++)
          _item(
            '$i-$j',
            Color(0xFF000000 | rng.nextInt(0xFFFFFF)),
            pattern: ClothingPattern.values[rng.nextInt(
              ClothingPattern.values.length,
            )],
            category: ClothingCategory.values[rng.nextInt(
              ClothingCategory.values.length,
            )],
          ),
      ];
      final s = scoreOutfit(items, undertones[rng.nextInt(undertones.length)]);
      expect(s.percent, inInclusiveRange(0, 100));
    }
  });
}
