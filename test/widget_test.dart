import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:wearwhat/app/app_router.dart';
import 'package:wearwhat/app/routes.dart';
import 'package:wearwhat/data/ai_service.dart';
import 'package:wearwhat/data/app_state.dart';
import 'package:wearwhat/data/image_processor.dart';
import 'package:wearwhat/data/mappers.dart';
import 'package:wearwhat/data/models.dart';
import 'package:wearwhat/data/uuid.dart';
import 'package:wearwhat/main.dart';
import 'package:wearwhat/theme/app_colors.dart';
import 'package:wearwhat/theme/app_theme.dart';
import 'package:wearwhat/widgets/clothing_art.dart';
import 'package:wearwhat/widgets/item_image.dart';


void main() {
  // Test tidak boleh download font dari internet.
  GoogleFonts.config.allowRuntimeFetching = false;


  testWidgets('Welcome screen tampil dengan tombol Sign Up dan Log In', (
    tester,
  ) async {
    await tester.pumpWidget(const WearWhatApp());
    expect(find.text('Sign Up'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
  });


  testWidgets('Log In dengan email salah menampilkan pesan error', (
    tester,
  ) async {
    await tester.pumpWidget(const WearWhatApp());
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'bukan-email');
    await tester.tap(find.widgetWithText(FilledButton, 'Log In'));
    await tester.pump();
    expect(find.text('Enter a valid email and password.'), findsOneWidget);
  });


  testWidgets('Akun baru tanpa data: semua tab tampil tanpa error', (
    tester,
  ) async {
    // Ukuran layar HP (412 x 917), sama dengan frame Figma.
    tester.view.physicalSize = const Size(1236, 2751);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    AppState.instance.logout();
    await tester.pumpWidget(const WearWhatApp(initialRoute: Routes.main));
    await tester.pumpAndSettle();
    expect(find.text("Today's Outfit"), findsOneWidget);
    for (final tab in ['Wardrobe', 'Calendar', 'Profile', 'Home']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });


  test('newUuid menghasilkan UUID versi 4 yang unik', () {
    final id = newUuid();
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(id),
      isTrue,
    );
    expect(newUuid(), isNot(id));
  });


  test(
    'Baju, outfit, dan profil tetap sama setelah diubah ke baris Supabase',
    () {
      final item = ClothingItem(
        id: newUuid(),
        category: ClothingCategory.bottom,
        color: const Color(0xFF243656),
        seasons: {Season.summer, Season.rainy},
        worn: 3,
        lastWorn: DateTime(2026, 11, 20, 8, 30),
        cooldown: true,
        photoPath: 'user/abc.jpg',
      );
      final itemBack = itemFromRow(itemToRow(item));
      expect(itemBack.category, item.category);
      expect(itemBack.color, item.color);
      expect(itemBack.seasons, item.seasons);
      expect(itemBack.worn, 3);
      expect(itemBack.lastWorn, item.lastWorn);
      expect(itemBack.cooldown, isTrue);
      expect(itemBack.photoPath, 'user/abc.jpg');


      final outfit = Outfit(
        id: newUuid(),
        name: 'Outfit 1',
        items: {ClothingCategory.top: 'a', ClothingCategory.shoes: 'b'},
        lastWornOn: DateTime(2026, 11, 24),
      );
      final outfitBack = outfitFromRow(outfitToRow(outfit));
      expect(outfitBack.name, 'Outfit 1');
      expect(outfitBack.items, outfit.items);
      expect(outfitBack.lastWornOn, DateTime(2026, 11, 24));


      final user = UserProfile(
        name: 'Alex',
        age: 21,
        gender: Gender.female,
        skinTone: 4,
      );
      final userBack = profileFromRow(profileToRow('user-id', user));
      expect(userBack.name, 'Alex');
      expect(userBack.age, 21);
      expect(userBack.gender, Gender.female);
      expect(userBack.skinTone, 4);
    },
  );


  test('Mark as Worn menambah worn dan Undo mengembalikannya', () {
    final state = AppState.instance..logout();
    final top = ClothingItem(
      id: 't',
      category: ClothingCategory.top,
      color: const Color(0xFFFFFFFF),
      worn: 2,
    );
    final outfit = Outfit(
      id: 'o',
      name: 'Outfit 1',
      items: {ClothingCategory.top: 't'},
    );
    state.items.add(top);
    state.outfits.add(outfit);


    state.markWorn(outfit);
    expect(top.worn, 3);
    expect(top.cooldown, isTrue);
    expect(state.isWornToday(outfit), isTrue);


    state.undoWorn(outfit);
    expect(top.worn, 2);
    expect(top.cooldown, isFalse);
    expect(state.isWornToday(outfit), isFalse);
    state.logout();
  });

  test(
    'Mapper ClothingItem menjaga subtype, pattern, styleTags dan aman untuk baris lama',
    () {
      final item = ClothingItem(
        id: newUuid(),
        category: ClothingCategory.top,
        subtype: ClothingSubtype.hoodie,
        pattern: ClothingPattern.graphic,
        styleTags: {'casual', 'streetwear'},
        color: const Color(0xFF5A4126),
        seasons: {Season.autumn, Season.winter},
      );
      final back = itemFromRow(itemToRow(item));
      expect(back.subtype, ClothingSubtype.hoodie);
      expect(back.pattern, ClothingPattern.graphic);
      expect(back.styleTags, {'casual', 'streetwear'});
      expect(back.displayName, 'Hoodie');

      final legacy = itemFromRow(itemToLegacyRow(item));
      expect(legacy.subtype, isNull);
      expect(legacy.pattern, ClothingPattern.solid);
      expect(legacy.styleTags, isEmpty);
      expect(legacy.displayName, 'Top');
    },
  );

  test('ClothingSubtype.tryParse dan ClothingPattern.tryParse fleksibel', () {
    expect(ClothingSubtype.tryParse('tshirt'), ClothingSubtype.tshirt);
    expect(ClothingSubtype.tryParse('t_shirt'), ClothingSubtype.tshirt);
    expect(ClothingSubtype.tryParse('T-Shirt'), ClothingSubtype.tshirt);
    expect(ClothingSubtype.tryParse('tank_top'), ClothingSubtype.tankTop);
    expect(ClothingSubtype.tryParse('bucket_hat'), ClothingSubtype.bucketHat);
    expect(ClothingSubtype.tryParse('unknown_type'), isNull);
    expect(ClothingSubtype.tryParse(null), isNull);

    expect(ClothingPattern.tryParse('striped'), ClothingPattern.striped);
    expect(ClothingPattern.tryParse('PLAID'), ClothingPattern.plaid);
    expect(ClothingPattern.tryParse('weird'), ClothingPattern.solid);
    expect(ClothingPattern.tryParse(null), ClothingPattern.solid);
  });

  testWidgets(
    'ClothingArt & OutfitArt merender semua 22 subtype dan pola tanpa error',
    (tester) async {
      final items = <ClothingItem>[
        for (var i = 0; i < ClothingSubtype.values.length; i++)
          ClothingItem(
            id: 'st_$i',
            category: ClothingSubtype.values[i].category,
            subtype: ClothingSubtype.values[i],
            pattern: ClothingPattern.values[i % ClothingPattern.values.length],
            color: i.isEven
                ? const Color(0xFF1E1E1E)
                : const Color(0xFFF7F5F0),
          ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  Wrap(
                    children: [
                      for (final it in items)
                        ClothingArt.fromItem(it, size: 48),
                    ],
                  ),
                  OutfitArt(
                    items: [
                      items.firstWhere(
                        (i) => i.category == ClothingCategory.hat,
                      ),
                      items.firstWhere(
                        (i) => i.category == ClothingCategory.top,
                      ),
                      items.firstWhere(
                        (i) => i.category == ClothingCategory.bottom,
                      ),
                      items.firstWhere(
                        (i) => i.category == ClothingCategory.shoes,
                      ),
                    ],
                    height: 160,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ItemDetailScreen menampilkan detail baju 2D tanpa error',
    (tester) async {
      addTearDown(AppState.instance.logout);
      final withPhoto = ClothingItem(
        id: 'with_photo',
        category: ClothingCategory.top,
        subtype: ClothingSubtype.shirt,
        color: const Color(0xFF243656),
        photoUrl: 'https://example.com/photo.png',
      );
      final noPhoto = ClothingItem(
        id: 'no_photo',
        category: ClothingCategory.bottom,
        subtype: ClothingSubtype.jeans,
        color: const Color(0xFF4A6A96),
      );
      AppState.instance
        ..logout()
        ..items.addAll([withPhoto, noPhoto]);

      Future<void> openDetail(String itemId) async {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(itemId),
            theme: AppTheme.dark,
            onGenerateRoute: onGenerateRoute,
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    Routes.itemDetail,
                    arguments: itemId,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      }

      await openDetail('with_photo');
      expect(find.text('Shirt'), findsOneWidget);
      expect(find.byType(ItemImage), findsOneWidget);
      expect(tester.takeException(), isNull);

      await openDetail('no_photo');
      expect(find.text('Jeans'), findsOneWidget);
      expect(find.byType(ItemImage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test('parseClothingAnalysis memvalidasi JSON valid dan edge cases', () {
    final valid = parseClothingAnalysis(
      jsonEncode({
        'isClothing': true,
        'category': 'top',
        'subtype': 't_shirt',
        'color': '#1E1E1E',
        'pattern': 'graphic',
        'styleTags': ['Casual', 'Streetwear', ''],
        'seasons': ['summer', 'invalid_season'],
        'garmentDescription': 'Black ringer tee with white trims',
        'box2d': [150, 200, 750, 800],
        'confidence': 0.94,
      }),
    );
    expect(valid.isClothing, isTrue);
    expect(valid.category, ClothingCategory.top);
    expect(valid.subtype, ClothingSubtype.tshirt);
    expect(valid.color, const Color(0xFF1E1E1E));
    expect(valid.pattern, ClothingPattern.graphic);
    expect(valid.styleTags, {'casual', 'streetwear'});
    expect(valid.seasons, {Season.summer});
    expect(valid.box2d, [150, 200, 750, 800]);
    expect(valid.confidence, 0.94);

    // Subtype tidak cocok kategori, warna invalid, box2d invalid, confidence di luar rentang, isClothing false
    final edge = parseClothingAnalysis(
      jsonEncode({
        'isClothing': false,
        'category': 'shoes',
        'subtype': 'hoodie',
        'color': 'not-a-hex',
        'pattern': 'unknown',
        'seasons': [],
        'garmentDescription': '',
        'box2d': [900, 100, 200, 500],
        'confidence': 1.8,
      }),
    );
    expect(edge.isClothing, isFalse);
    expect(edge.category, ClothingCategory.shoes);
    expect(edge.subtype, isNull);
    expect(edge.color, const Color(0xFF4A4A4A));
    expect(edge.pattern, ClothingPattern.solid);
    expect(edge.seasons, {Season.summer});
    expect(edge.box2d, isNull);
    expect(edge.confidence, 1.0);
  });

  test('AiService.analyzeClothing bekerja dengan MockClient', () async {
    final fakePhoto = Uint8List.fromList(
      img.encodeJpg(img.Image(width: 16, height: 16)),
    );
    final mockClient = MockClient((req) async {
      return http.Response(
        jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text': jsonEncode({
                      'isClothing': true,
                      'category': 'top',
                      'subtype': 'tshirt',
                      'color': '#1E1E1E',
                      'pattern': 'graphic',
                      'styleTags': ['casual'],
                      'seasons': ['summer'],
                      'garmentDescription': 'Black ringer tee',
                      'confidence': 0.91,
                    }),
                  },
                ],
              },
            },
          ],
        }),
        200,
      );
    });

    final service = AiService(client: mockClient, apiKey: 'test-key');
    final analysis = await service.analyzeClothing(fakePhoto);
    expect(analysis.category, ClothingCategory.top);
    expect(analysis.subtype, ClothingSubtype.tshirt);
    expect(analysis.color, const Color(0xFF1E1E1E));
  });

  test('cropByBox2d memotong foto sesuai bounding box normalisasi 0..1000', () {
    final src = img.Image(width: 100, height: 100);
    final rawJpg = Uint8List.fromList(img.encodeJpg(src));
    final croppedBytes = cropByBox2d(rawJpg, [200, 250, 700, 750]);
    expect(croppedBytes, isNotNull);
    final out = img.decodeImage(croppedBytes!)!;
    expect(out.width, lessThan(80));
    expect(out.height, lessThan(80));
    expect(out.width, greaterThanOrEqualTo(45));
    expect(out.height, greaterThanOrEqualTo(45));
    expect(cropByBox2d(rawJpg, [700, 100, 200, 500]), isNull);
  });

  testWidgets('AddClothesReviewScreen tampil aman dalam mode manual tanpa foto', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        onGenerateRoute: onGenerateRoute,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () =>
                  Navigator.pushNamed(context, Routes.addClothesReview),
              child: const Text('Review'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();

    expect(find.text('Review Item'), findsOneWidget);
    expect(find.text('Tag it yourself'), findsOneWidget);
    expect(find.text('Save to Wardrobe'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Route itemDetail dan outfitDetail aman saat arguments null (refresh browser)',
    (tester) async {
      await tester.pumpWidget(
        const WearWhatApp(initialRoute: Routes.itemDetail),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Sign Up'), findsOneWidget);

      await tester.pumpWidget(
        const WearWhatApp(
          key: ValueKey('outfit_null'),
          initialRoute: Routes.outfitDetail,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Sign Up'), findsOneWidget);
    },
  );

  test('adaptiveCardColor memilih kontras gelap untuk baju putih dan krem untuk baju gelap', () {
    expect(adaptiveCardColor(const Color(0xFFF7F5F0)), const Color(0xFF2B2A27));
    expect(adaptiveCardColor(const Color(0xFF1E1E1E)), AppColors.paper);
    expect(adaptiveCardColor(const Color(0xFF243656)), AppColors.paper);
    expect(
      adaptiveCardColor(const Color(0xFFF7F5F0), dimmed: true),
      const Color(0xFF1F1E1C),
    );
  });

  test('AiService otomatis fallback ke model berikutnya jika model pertama 503', () async {
    final fakePhoto = Uint8List.fromList(
      img.encodeJpg(img.Image(width: 16, height: 16)),
    );
    final calledModels = <String>[];
    final mockClient = MockClient((req) async {
      calledModels.add(req.url.path);
      if (calledModels.length == 1) {
        return http.Response('{"error":{"message":"Overloaded"}}', 503);
      }
      return http.Response(
        jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text': jsonEncode({
                      'isClothing': true,
                      'category': 'top',
                      'subtype': 'tshirt',
                      'color': '#1E1E1E',
                      'pattern': 'graphic',
                      'styleTags': ['casual'],
                      'seasons': ['summer'],
                      'garmentDescription': 'Black graphic tee',
                      'confidence': 0.9,
                    }),
                  },
                ],
              },
            },
          ],
        }),
        200,
      );
    });

    final service = AiService(client: mockClient, apiKey: 'test-key');
    final res = await service.analyzeClothing(fakePhoto);
    expect(calledModels.length, 2);
    expect(calledModels[0], contains('gemini-3.1-flash-lite'));
    expect(calledModels[1], contains('gemini-3.7-flash'));
    expect(res.subtype, ClothingSubtype.tshirt);
  });

  testWidgets(
    'Tombol Google di Login dan Sign Up memanggil AuthService.signInWithGoogle',
    (tester) async {
      await tester.pumpWidget(const WearWhatApp(initialRoute: Routes.login));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.tap(find.text('Continue with Google'));
      await tester.pump();
      expect(
        find.text('Supabase is not set up. Run the app with env.json.'),
        findsOneWidget,
      );

      await tester.pumpWidget(
        const WearWhatApp(
          key: ValueKey('signup_google'),
          initialRoute: Routes.signup,
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sign up with Google'));
      await tester.tap(find.text('Sign up with Google'));
      await tester.pump();
      expect(
        find.text('Supabase is not set up. Run the app with env.json.'),
        findsOneWidget,
      );
    },
  );
}
