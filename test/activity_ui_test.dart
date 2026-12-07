import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wearwhat/data/models.dart';
import 'package:wearwhat/screens/add/add_outfit_screen.dart';
import 'package:wearwhat/widgets/chips.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('Add Outfit menampilkan chip aktivitas dan bisa dipilih', (
    tester,
  ) async {
    // Ukuran layar HP, sama dengan widget_test.dart.
    tester.view.physicalSize = const Size(1236, 2751);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: AddOutfitScreen()));
    await tester.pump();

    for (final a in DayActivity.values) {
      expect(find.text(a.label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Gym'));
    await tester.pump();
    final gym = tester.widget<PillChip>(
      find.ancestor(of: find.text('Gym'), matching: find.byType(PillChip)),
    );
    expect(gym.selected, isTrue);
    expect(tester.takeException(), isNull);
  });
}
