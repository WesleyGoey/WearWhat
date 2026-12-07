import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wearwhat/data/models.dart';
import 'package:wearwhat/data/palette.dart';

void main() {
  test('neutral colours score at least 0.8 for every undertone', () {
    const neutrals = [
      Color(0xFF000000), // hitam
      Color(0xFFFFFFFF), // putih
      Color(0xFF808080), // abu
      Color(0xFFBDBDBD), // abu terang
    ];
    for (final u in Undertone.values) {
      for (final c in neutrals) {
        expect(paletteScore(c, u), greaterThanOrEqualTo(0.8), reason: '$u $c');
      }
    }
  });

  test('warm undertone: terracotta scores higher than icy blue', () {
    const terracotta = Color(0xFFC0643A);
    const iceBlue = Color(0xFFA8D8F0);
    expect(
      paletteScore(terracotta, Undertone.warm),
      greaterThan(paletteScore(iceBlue, Undertone.warm)),
    );
  });

  test('cool undertone: navy scores higher than mustard', () {
    const navy = Color(0xFF1F2A5A);
    const mustard = Color(0xFFD4A017);
    expect(
      paletteScore(navy, Undertone.cool),
      greaterThan(paletteScore(mustard, Undertone.cool)),
    );
  });

  test('scores stay within 0..1', () {
    for (final u in Undertone.values) {
      for (final c in const [Color(0xFFFF00FF), Color(0xFF00FF00), Color(0xFF123456)]) {
        final s = paletteScore(c, u);
        expect(s, inInclusiveRange(0.0, 1.0));
      }
    }
  });

  test('paletteVerdict maps score to label', () {
    expect(paletteVerdict(0.9), 'cocok');
    expect(paletteVerdict(0.5), 'lumayan');
    expect(paletteVerdict(0.1), 'kurang cocok');
  });

  test('Undertone.fromName defaults to neutral for null and unknown values', () {
    expect(Undertone.fromName(null), Undertone.neutral);
    expect(Undertone.fromName(''), Undertone.neutral);
    expect(Undertone.fromName('golden'), Undertone.neutral);
    expect(Undertone.fromName(' WARM '), Undertone.warm);
  });
}
