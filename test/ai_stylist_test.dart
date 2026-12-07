import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:wearwhat/data/ai_service.dart';
import 'package:wearwhat/data/models.dart';
import 'package:wearwhat/data/weather_service.dart';

void main() {
  test(
    'parseSkinToneAnalysis clamps toneIndex, normalizes undertone, and caps colours at 5',
    () {
      final result = parseSkinToneAnalysis(
        jsonEncode({
          'faceFound': true,
          'toneIndex': 9,
          'undertone': 'golden-olive',
          'flatteringColors': [
            'olive',
            'cream',
            'navy',
            'rust',
            'camel',
            'charcoal',
          ],
          'note': 'Warm earth tones suit you well.',
          'confidence': 1.4,
        }),
      );

      expect(result.faceFound, isTrue);
      expect(result.toneIndex, 5);
      expect(result.undertone, Undertone.neutral);
      expect(result.flatteringColors, ['olive', 'cream', 'navy', 'rust', 'camel']);
      expect(result.confidence, 1.0);
    },
  );

  test(
    'parseOutfitSuggestion keeps valid items and drops unknown, wrong-category, and cooldown items',
    () {
      final wardrobe = [
        ClothingItem(
          id: 'top-1',
          category: ClothingCategory.top,
          color: const Color(0xFFF7F5F0),
        ),
        ClothingItem(
          id: 'bottom-1',
          category: ClothingCategory.bottom,
          color: const Color(0xFF243656),
        ),
        ClothingItem(
          id: 'shoes-cool',
          category: ClothingCategory.shoes,
          color: const Color(0xFF1E1E1E),
          cooldown: true,
        ),
        ClothingItem(
          id: 'outer-1',
          category: ClothingCategory.outer,
          color: const Color(0xFF6B7445),
        ),
      ];

      final suggestion = parseOutfitSuggestion(
        jsonEncode({
          'topId': 'bottom-1', // kategori salah untuk slot top
          'bottomId': 'bottom-1',
          'outerId': 'outer-1',
          'shoesId': 'shoes-cool', // cooldown
          'hatId': 'does-not-exist', // tidak ada di lemari
          'message': 'Matched olive outer with navy trousers.',
        }),
        wardrobe,
      );

      expect(suggestion.items, {
        ClothingCategory.bottom: 'bottom-1',
        ClothingCategory.outer: 'outer-1',
      });
      expect(suggestion.message, 'Matched olive outer with navy trousers.');
    },
  );

  test(
    'parseOutfitSuggestion throws AiException when fewer than two valid items remain',
    () {
      final wardrobe = [
        ClothingItem(
          id: 'top-1',
          category: ClothingCategory.top,
          color: const Color(0xFFF7F5F0),
        ),
        ClothingItem(
          id: 'shoes-1',
          category: ClothingCategory.shoes,
          color: const Color(0xFF1E1E1E),
          cooldown: true,
        ),
      ];

      expect(
        () => parseOutfitSuggestion(
          jsonEncode({
            'topId': 'top-1',
            'bottomId': 'missing-bottom',
            'shoesId': 'shoes-1',
            'message': 'Incomplete look',
          }),
          wardrobe,
        ),
        throwsA(isA<AiException>()),
      );
    },
  );

  test(
    'AiService.suggestOutfit sends weather, skin tone, and wardrobe IDs and validates output',
    () async {
      String? capturedPrompt;
      final client = MockClient((request) async {
        final reqJson = jsonDecode(request.body) as Map<String, dynamic>;
        final contents = reqJson['contents'] as List;
        final parts = (contents.first as Map<String, dynamic>)['parts'] as List;
        capturedPrompt = (parts.first as Map<String, dynamic>)['text'] as String?;

        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'topId': 'item-top',
                        'bottomId': 'item-bottom',
                        'outerId': '',
                        'shoesId': 'item-shoes',
                        'hatId': '',
                        'message': 'Light cream tee for warm Surabaya weather.',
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

      final service = AiService(client: client, apiKey: 'test-key');
      final wardrobe = [
        ClothingItem(
          id: 'item-top',
          category: ClothingCategory.top,
          subtype: ClothingSubtype.tshirt,
          color: const Color(0xFFF7F5F0),
        ),
        ClothingItem(
          id: 'item-bottom',
          category: ClothingCategory.bottom,
          subtype: ClothingSubtype.jeans,
          color: const Color(0xFF243656),
        ),
        ClothingItem(
          id: 'item-shoes',
          category: ClothingCategory.shoes,
          subtype: ClothingSubtype.sneakers,
          color: const Color(0xFF1E1E1E),
        ),
      ];

      final suggestion = await service.suggestOutfit(
        wardrobe: wardrobe,
        user: UserProfile(name: 'Sean', age: 21, gender: Gender.male, skinTone: 3),
        weather: const CurrentWeather(
          temperature: 31,
          feelsLike: 34,
          condition: 'Clear',
          description: 'clear sky',
          city: 'Surabaya',
        ),
        request: 'chill cafe, earth tones',
      );

      expect(suggestion.items, {
        ClothingCategory.top: 'item-top',
        ClothingCategory.bottom: 'item-bottom',
        ClothingCategory.shoes: 'item-shoes',
      });
      expect(capturedPrompt, contains('Surabaya'));
      expect(capturedPrompt, contains('Tan'));
      expect(capturedPrompt, contains('item-top'));
    },
  );

  test(
    'AiService.detectSkinTone sends inline JPEG and parses tone analysis',
    () async {
      final tinyJpg = Uint8List.fromList(
        img.encodeJpg(img.Image(width: 4, height: 4)),
      );
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'faceFound': true,
                        'toneIndex': 3,
                        'undertone': 'warm',
                        'flatteringColors': ['olive', 'cream', 'terracotta'],
                        'note': 'Warm earthy shades brighten your complexion.',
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

      final service = AiService(client: client, apiKey: 'test-key');
      final analysis = await service.detectSkinTone(tinyJpg);

      expect(analysis.faceFound, isTrue);
      expect(analysis.toneIndex, 3);
      expect(analysis.undertone, Undertone.warm);
      expect(analysis.flatteringColors, ['olive', 'cream', 'terracotta']);
    },
  );

  test(
    'parseSkinToneAnalysis reads undertone when present, defaults to neutral when missing or odd',
    () {
      String parse(Map<String, Object?> extra) {
        final json = {
          'faceFound': true,
          'toneIndex': 2,
          'note': 'ok',
          ...extra,
        };
        return parseSkinToneAnalysis(jsonEncode(json)).undertone.name;
      }

      expect(parse({'undertone': 'Cool '}), 'cool');
      expect(parse({}), 'neutral');
      expect(parse({'undertone': 'purple'}), 'neutral');
      expect(parse({'undertone': 42}), 'neutral');
    },
  );

  test('DayActivity.tryParse is case-insensitive and null-safe', () {
    expect(DayActivity.tryParse('gym'), DayActivity.gym);
    expect(DayActivity.tryParse(' Work '), DayActivity.work);
    expect(DayActivity.tryParse('GYM'), DayActivity.gym);
    expect(DayActivity.tryParse(null), isNull);
    expect(DayActivity.tryParse('xyz'), isNull);
  });

  test('AiService.suggestOutfit adds the day activity to the prompt only when given', () async {
    Future<String?> capturePrompt(DayActivity? activity) async {
      String? captured;
      final client = MockClient((request) async {
        final reqJson = jsonDecode(request.body) as Map<String, dynamic>;
        final parts = ((reqJson['contents'] as List).first
                as Map<String, dynamic>)['parts'] as List;
        captured = (parts.first as Map<String, dynamic>)['text'] as String?;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'topId': 'item-top',
                        'bottomId': 'item-bottom',
                        'message': 'ok',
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
      final service = AiService(client: client, apiKey: 'test-key');
      await service.suggestOutfit(
        wardrobe: [
          ClothingItem(
            id: 'item-top',
            category: ClothingCategory.top,
            color: const Color(0xFFF7F5F0),
          ),
          ClothingItem(
            id: 'item-bottom',
            category: ClothingCategory.bottom,
            color: const Color(0xFF243656),
          ),
        ],
        user: UserProfile(name: 'Sean', age: 21, skinTone: 3),
        activity: activity,
      );
      return captured;
    }

    final withGym = await capturePrompt(DayActivity.gym);
    expect(withGym, contains('Day activity: Gym'));

    final withoutActivity = await capturePrompt(null);
    expect(withoutActivity, isNot(contains('Day activity')));
  });
}
