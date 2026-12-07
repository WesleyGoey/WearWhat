import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wearwhat/data/app_state.dart';
import 'package:wearwhat/data/models.dart';
import 'package:wearwhat/data/trends.dart';
import 'package:wearwhat/screens/trends/trends_screen.dart';
import 'package:wearwhat/theme/app_theme.dart';


void main() {
  // Test tidak boleh download font dari internet.
  GoogleFonts.config.allowRuntimeFetching = false;

  ClothingItem item(String id, Set<String> tags) => ClothingItem(
    id: id,
    category: ClothingCategory.top,
    color: const Color(0xFF000000),
    styleTags: tags,
  );

  test('trendMatch: lemari kosong = 0', () {
    expect(trendMatch(seedTrends.first, []), 0);
  });

  test('trendMatch: seluruh baju punya tag tren = 1.0', () {
    final t = seedTrends.first;
    final wardrobe = [item('a', t.styleTags), item('b', t.styleTags)];
    expect(trendMatch(t, wardrobe), 1.0);
  });

  test('trendMatch: sebagian baju cocok = proporsi yang benar', () {
    final t = seedTrends.first;
    final tag = t.styleTags.first;
    final wardrobe = [
      item('a', {tag}),
      item('b', {'zzz_tidak_cocok'}),
      item('c', {}),
      item('d', {tag, 'zzz_tidak_cocok'}),
    ];
    expect(trendMatch(t, wardrobe), 0.5);
  });

  test('seedTrends tidak kosong dan nama unik', () {
    expect(seedTrends, isNotEmpty);
    final names = seedTrends.map((t) => t.name.toLowerCase()).toSet();
    expect(names.length, seedTrends.length);
  });

  testWidgets('TrendsScreen tampil dengan kartu tren di layar HP tanpa exception', (
    tester,
  ) async {
    // Ukuran layar HP (412 x 917), sama dengan tes Home.
    tester.view.physicalSize = const Size(1236, 2751);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    AppState.instance.logout();

    // Supabase belum init di tes, jadi fetch() harus jatuh ke seed.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: TrendsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Trending'), findsOneWidget);
    expect(find.text(seedTrends.first.name), findsOneWidget);
    expect(find.text('Add clothes to see your match'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
