import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wearwhat/data/app_state.dart';
import 'package:wearwhat/data/models.dart';
import 'package:wearwhat/data/style_profile.dart';
import 'package:wearwhat/screens/profile/style_identity_screen.dart';

ClothingItem _item(
  String id, {
  ClothingCategory category = ClothingCategory.top,
  ClothingSubtype? subtype,
  Set<String> tags = const {},
  Color color = const Color(0xFF1F2A5A),
  int worn = 0,
}) => ClothingItem(
  id: id,
  category: category,
  color: color,
  subtype: subtype,
  styleTags: tags,
  worn: worn,
);

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  test('lemari kosong: itemCount 0, gap null, experiment terisi', () {
    final p = analyzeStyle(const [], Undertone.neutral);
    expect(p.itemCount, 0);
    expect(p.gap, isNull);
    expect(p.experiment, isNotEmpty);
    expect(p.dominantColors, isEmpty);
  });

  test('hoodie + sneakers bertag streetwear: arketipe teratas Streetwear', () {
    final items = [
      _item('a', subtype: ClothingSubtype.hoodie, tags: {'streetwear'}),
      _item(
        'b',
        category: ClothingCategory.shoes,
        subtype: ClothingSubtype.sneakers,
        tags: {'streetwear'},
      ),
    ];
    final p = analyzeStyle(items, Undertone.neutral);
    expect(p.archetypes.first.name, 'Streetwear');
    expect(p.archetypes.first.percent, 100);
  });

  test('persen arketipe berjumlah 100 bila ada data', () {
    final items = [
      _item('a', tags: {'minimalist', 'classic'}),
      _item('b', tags: {'sporty'}),
      _item('c', tags: {'edgy'}),
      _item('d', tags: {'casual', 'formal'}),
      _item('e', tags: {'street'}),
      _item('f'),
      _item('g', tags: {'smart_casual'}),
    ];
    final p = analyzeStyle(items, Undertone.warm);
    final sum = p.archetypes.fold<int>(0, (s, a) => s + a.percent);
    expect(sum, inInclusiveRange(99, 101));
    expect(p.archetypes, hasLength(6));
    expect(p.archetypes.every((a) => a.percent >= 0), isTrue);
    expect(p.gap, isNotNull);
  });

  test(
    'gap hanya dari arketipe yang sudah ada saat lemari berisi banyak gaya',
    () {
      final items = [
        _item('a', tags: {'streetwear'}),
        _item('b', tags: {'streetwear'}),
        _item('c', tags: {'streetwear'}),
        _item('d', tags: {'minimalist'}),
        _item('e', tags: {'sporty'}),
      ];
      final p = analyzeStyle(items, Undertone.cool);
      expect(p.gap, anyOf('Minimalist', 'Sporty'));
      expect(p.experiment, contains(p.gap!));
    },
  );

  test('dominantColors maks 5 dan warna mirip dikelompokkan', () {
    final colors = [
      for (var i = 0; i < 12; i++)
        HSLColor.fromAHSL(1, i * 30.0, 0.8, 0.5).toColor(),
    ];
    final items = [
      for (var i = 0; i < colors.length; i++) _item('$i', color: colors[i]),
      _item('same1', color: const Color(0xFF1F2A5A)),
      _item('same2', color: const Color(0xFF1F2A5B)),
    ];
    final p = analyzeStyle(items, Undertone.neutral);
    expect(p.dominantColors.length, lessThanOrEqualTo(5));
    expect(p.dominantColors.isNotEmpty, isTrue);
  });

  testWidgets('StyleIdentityScreen aman untuk lemari kosong', (tester) async {
    // Ukuran layar HP, sama dengan activity_ui_test.dart.
    tester.view.physicalSize = const Size(1236, 2751);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(AppState.instance.items.clear);

    await tester.pumpWidget(const MaterialApp(home: StyleIdentityScreen()));
    await tester.pump();

    expect(find.text('Style Identity'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('StyleIdentityScreen menampilkan hasil dengan beberapa item', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1236, 2751);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(AppState.instance.items.clear);

    AppState.instance.items
      ..clear()
      ..addAll([
        _item(
          'a',
          subtype: ClothingSubtype.hoodie,
          tags: {'streetwear'},
          color: const Color(0xFF6B2D5C),
        ),
        _item(
          'b',
          category: ClothingCategory.shoes,
          subtype: ClothingSubtype.sneakers,
          tags: {'streetwear', 'sporty'},
        ),
        _item('c', subtype: ClothingSubtype.blazer, tags: {'formal'}),
      ]);

    await tester.pumpWidget(const MaterialApp(home: StyleIdentityScreen()));
    await tester.pump();

    expect(find.text("This week's experiment"), findsOneWidget);
    expect(find.textContaining('Palette fit: '), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
