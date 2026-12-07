import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wearwhat/data/app_state.dart';
import 'package:wearwhat/data/models.dart';
import 'package:wearwhat/screens/add/add_outfit_screen.dart';
import 'package:wearwhat/widgets/clothing_art.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('Add Outfit shows a match score after 2 items are picked', (
    tester,
  ) async {
    addTearDown(AppState.instance.logout);
    AppState.instance
      ..logout()
      ..items.addAll([
        ClothingItem(
          id: 'top1',
          category: ClothingCategory.top,
          color: const Color(0xFFFFFFFF),
        ),
        ClothingItem(
          id: 'bot1',
          category: ClothingCategory.bottom,
          color: const Color(0xFF1F2A5A),
        ),
      ]);

    // Ukuran layar HP, sama dengan activity_ui_test.dart.
    tester.view.physicalSize = const Size(1236, 2751);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: AddOutfitScreen()));
    await tester.pump();

    final grid = find.byType(GridView);
    Finder cards() =>
        find.descendant(of: grid, matching: find.byType(PaperCard));

    expect(find.text('Match score'), findsNothing);

    await tester.tap(cards().first);
    await tester.pump();
    expect(find.text('Match score'), findsNothing);

    await tester.tap(find.text('Bottom'));
    await tester.pump();
    await tester.tap(cards().first);
    await tester.pump();

    expect(find.text('Match score'), findsOneWidget);
    expect(find.textContaining('%'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
