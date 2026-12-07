import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'ai_config.dart';
import 'image_processor.dart';
import 'models.dart';
import 'palette.dart';
import 'weather_service.dart';

/// Error yang ramah pengguna dari layanan AI.
class AiException implements Exception {
  AiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  bool get isQuotaError => statusCode == 429;

  @override
  String toString() => message;
}

/// Hasil analisis Vision untuk satu foto pakaian.
class ClothingAnalysis {
  const ClothingAnalysis({
    required this.category,
    required this.subtype,
    required this.color,
    required this.pattern,
    required this.styleTags,
    required this.seasons,
    required this.garmentDescription,
    required this.confidence,
    required this.isClothing,
    this.isWorn = false,
    this.box2d,
  });

  final ClothingCategory category;
  final ClothingSubtype? subtype;
  final Color color;
  final ClothingPattern pattern;
  final Set<String> styleTags;
  final Set<Season> seasons;
  final String garmentDescription;
  final double confidence;
  final bool isClothing;

  /// True kalau baju sedang dipakai orang (bukan diletakkan datar).
  final bool isWorn;

  /// Bounding box `[ymin, xmin, ymax, xmax]` dalam skala 0..1000.
  final List<int>? box2d;
}

/// Hasil analisis skin tone dari selfie (foto wajah tidak pernah disimpan).
class SkinToneAnalysis {
  const SkinToneAnalysis({
    required this.faceFound,
    required this.toneIndex,
    required this.undertone,
    required this.flatteringColors,
    required this.note,
    required this.confidence,
  });

  final bool faceFound;
  final int toneIndex; // Index 0..5 ke skinTones
  final Undertone undertone;
  final List<String> flatteringColors; // maksimal 5 nama warna
  final String note;
  final double confidence;
}

/// Rekomendasi outfit terpersonalisasi dari AI Stylist.
class OutfitSuggestion {
  const OutfitSuggestion({required this.items, required this.message});

  final Map<ClothingCategory, String> items;
  final String message;
}

Map<String, dynamic> _decodeJsonObject(String jsonText) {
  var cleaned = jsonText.trim();
  if (cleaned.startsWith('```')) {
    cleaned = cleaned
        .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
        .replaceFirst(RegExp(r'\s*```$'), '')
        .trim();
  }

  final decoded = jsonDecode(cleaned);
  if (decoded is! Map<String, dynamic>) {
    throw AiException('Invalid AI JSON structure.');
  }
  return decoded;
}

String _colorHex(Color color) {
  final rgb = (color.toARGB32() & 0xFFFFFF)
      .toRadixString(16)
      .padLeft(6, '0')
      .toUpperCase();
  return '#$rgb';
}

ClothingAnalysis parseClothingAnalysis(String jsonText) {
  final decoded = _decodeJsonObject(jsonText);

  final rawCat = (decoded['category'] as String? ?? '').trim().toLowerCase();
  final category =
      ClothingCategory.values
          .where((c) => c.name == rawCat)
          .firstOrNull ??
      ClothingCategory.top;

  final parsedSubtype = ClothingSubtype.tryParse(decoded['subtype'] as String?);
  final subtype =
      parsedSubtype != null && parsedSubtype.category == category
      ? parsedSubtype
      : null;

  final color = _parseHexColor(decoded['color'] as String?);
  final pattern = ClothingPattern.tryParse(decoded['pattern'] as String?);

  final styleTags = <String>{};
  final rawTags = decoded['styleTags'];
  if (rawTags is List) {
    for (final t in rawTags) {
      if (t is String) {
        final norm = t.trim().toLowerCase();
        if (norm.isNotEmpty) styleTags.add(norm);
      }
      if (styleTags.length >= 5) break;
    }
  }

  final seasons = <Season>{};
  final rawSeasons = decoded['seasons'];
  if (rawSeasons is List) {
    for (final s in rawSeasons) {
      if (s is String) {
        final match = Season.values
            .where((v) => v.name == s.trim().toLowerCase())
            .firstOrNull;
        if (match != null) seasons.add(match);
      }
    }
  }
  if (seasons.isEmpty) seasons.add(Season.summer);

  final desc = (decoded['garmentDescription'] as String? ?? '').trim();
  final rawConf = decoded['confidence'];
  final confidence =
      (rawConf is num ? rawConf.toDouble() : 0.7).clamp(0.0, 1.0);
  final isClothing =
      decoded['isClothing'] is bool ? decoded['isClothing'] as bool : true;
  final isWorn = decoded['isWorn'] is bool ? decoded['isWorn'] as bool : false;

  List<int>? box2d;
  final rawBox = decoded['box2d'];
  if (rawBox is List && rawBox.length == 4) {
    final nums = [
      for (final v in rawBox)
        if (v is num) v.round().clamp(0, 1000),
    ];
    if (nums.length == 4 && nums[0] < nums[2] && nums[1] < nums[3]) {
      box2d = nums;
    }
  }

  return ClothingAnalysis(
    category: category,
    subtype: subtype,
    color: color,
    pattern: pattern,
    styleTags: styleTags,
    seasons: seasons,
    garmentDescription: desc,
    confidence: confidence,
    isClothing: isClothing,
    isWorn: isWorn,
    box2d: box2d,
  );
}

Color _parseHexColor(String? raw) {
  if (raw == null) return const Color(0xFF4A4A4A);
  var hex = raw.trim().replaceFirst('#', '');
  if (hex.length == 6) hex = 'FF$hex';
  if (hex.length == 8) {
    final value = int.tryParse(hex, radix: 16);
    if (value != null) return Color(value);
  }
  return const Color(0xFF4A4A4A);
}

SkinToneAnalysis parseSkinToneAnalysis(String jsonText) {
  final decoded = _decodeJsonObject(jsonText);

  final faceFound =
      decoded['faceFound'] is bool ? decoded['faceFound'] as bool : true;
  final rawTone = decoded['toneIndex'];
  final toneIndex =
      (rawTone is num ? rawTone.round() : 2).clamp(0, skinTones.length - 1);

  // Respons lama tanpa undertone tetap diterima sebagai neutral.
  final rawUndertone = decoded['undertone'];
  final undertone = Undertone.fromName(
    rawUndertone is String ? rawUndertone : null,
  );

  final flatteringColors = <String>[];
  final rawColors = decoded['flatteringColors'];
  if (rawColors is List) {
    for (final c in rawColors) {
      if (c is String && c.trim().isNotEmpty) {
        flatteringColors.add(c.trim());
      }
      if (flatteringColors.length >= 5) break;
    }
  }

  final note = (decoded['note'] as String? ?? '').trim();
  final rawConf = decoded['confidence'];
  final confidence =
      (rawConf is num ? rawConf.toDouble() : 0.7).clamp(0.0, 1.0);

  return SkinToneAnalysis(
    faceFound: faceFound,
    toneIndex: toneIndex,
    undertone: undertone,
    flatteringColors: flatteringColors,
    note: note,
    confidence: confidence,
  );
}

OutfitSuggestion parseOutfitSuggestion(
  String jsonText,
  List<ClothingItem> wardrobe,
) {
  final decoded = _decodeJsonObject(jsonText);
  final byId = {for (final item in wardrobe) item.id: item};

  const slotKeys = {
    ClothingCategory.top: 'topId',
    ClothingCategory.bottom: 'bottomId',
    ClothingCategory.outer: 'outerId',
    ClothingCategory.shoes: 'shoesId',
    ClothingCategory.hat: 'hatId',
    ClothingCategory.accessory: 'accessoryId',
  };

  final items = <ClothingCategory, String>{};
  for (final entry in slotKeys.entries) {
    final rawId = decoded[entry.value];
    if (rawId is! String) continue;
    final id = rawId.trim();
    if (id.isEmpty) continue;
    final candidate = byId[id];
    if (candidate == null ||
        candidate.category != entry.key ||
        candidate.cooldown) {
      continue;
    }
    items[entry.key] = candidate.id;
  }

  final hasCoreGarment =
      items.containsKey(ClothingCategory.top) ||
      items.containsKey(ClothingCategory.bottom);
  if (!hasCoreGarment || items.length < 2) {
    throw AiException(
      'AI could not build a valid outfit from your wardrobe.',
    );
  }

  final rawMessage = (decoded['message'] as String? ?? '').trim();
  final message = rawMessage.isEmpty
      ? 'Here is an outfit picked for your wardrobe, weather, and skin tone.'
      : rawMessage;

  return OutfitSuggestion(items: items, message: message);
}

/// Layanan AI (sementara memanggil Gemini REST API langsung dari tahap dev;
/// akan dipindah ke Supabase Edge Functions pada Part 6).
class AiService {
  AiService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _apiKey = apiKey ?? AiConfig.geminiApiKey;

  final http.Client _client;
  final String _apiKey;

  void _ensureConfigured() {
    if (_apiKey.isEmpty) {
      throw AiException('GEMINI_API_KEY is not configured in env.json.');
    }
  }

  /// Panggil model Gemini secara berurutan (fallback otomatis bila timeout atau 503/500/404).
  Future<http.Response> _postWithFallback(
    Map<String, dynamic> body, {
    Duration perModelTimeout = const Duration(seconds: 15),
  }) async {
    AiException? lastError;
    final encodedBody = jsonEncode(body);

    for (final model in AiConfig.geminiFallbackModels) {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$_apiKey',
      );
      try {
        final res = await _client
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: encodedBody,
            )
            .timeout(perModelTimeout);

        if (res.statusCode >= 200 && res.statusCode < 300) {
          return res;
        }

        final err = AiException(
          _extractErrorMessage(res.body, res.statusCode),
          statusCode: res.statusCode,
        );
        if (res.statusCode == 400 ||
            res.statusCode == 401 ||
            res.statusCode == 403) {
          throw err;
        }
        debugPrint('Gemini model $model failed (${res.statusCode}), trying fallback.');
        lastError = err;
      } on AiException {
        rethrow;
      } catch (e) {
        debugPrint('Gemini model $model error ($e), trying fallback.');
        lastError = AiException(e.toString());
      }
    }

    throw lastError ?? AiException('All Gemini models failed.');
  }

  /// Langkah 1: Analisis foto untuk mengenali jenis, warna kain asli, pola, dan musim.
  Future<ClothingAnalysis> analyzeClothing(
    Uint8List rawPhoto, {
    ClothingCategory? focusCategory,
  }) async {
    _ensureConfigured();
    final prepared = await compute(preparePhotoForAiTask, rawPhoto);

    final focusHint = focusCategory == null
        ? 'Identify the primary/central garment in the photo (if worn by a person, prioritize the main upper garment unless clearly showcasing shoes, pants, hat, accessory, or outer layer).'
        : 'Specifically isolate and analyze the "${focusCategory.name}" (${focusCategory.label}) item visible in the photo.';

    final prompt = '''
You are a fashion computer-vision assistant for WearWhat.
$focusHint

Return strict JSON matching the schema:
- isClothing: false only if there is no clothing/footwear/hat/accessory at all in the image.
- isWorn: true if the garment is being worn by a person; false if it is laid flat, hung, or shown alone.
- category: one of top, bottom, outer, shoes, hat, accessory (bags, watches, belts, glasses, jewelry).
- subtype: closest match from [tshirt, shirt, polo, hoodie, sweater, tankTop, blouse, jeans, trousers, shorts, skirt, jacket, blazer, cardigan, coat, sneakers, loafers, boots, sandals, cap, beanie, bucketHat, bag, watch, belt, glasses, jewelry].
- color: hex #RRGGBB representing the TRUE base fabric color of the target garment ONLY (ignore skin, hands, room background, and warm/cool lighting cast).
- pattern: one of solid, striped, plaid, graphic.
- styleTags: 1 to 4 lowercase tags chosen ONLY from: casual, sporty, formal, smart_casual, classic, streetwear, minimalist, edgy, grunge, vintage, romantic, feminine, outdoor.
- seasons: 1 to 3 suitable seasons from [spring, summer, autumn, winter, rainy].
- garmentDescription: concise 1-sentence visual description of the target garment's exact silhouette, collar/sleeve trims, logos, prints, buttons, or pockets so an image editor can reconstruct it cleanly as a 2D flat-lay.
- box2d: tight 2D bounding box [ymin, xmin, ymax, xmax] normalized 0..1000 around ONLY the target garment (exclude face, background, and other people).
- confidence: 0.0 to 1.0.
''';

    final body = {
      'contents': [
        {
          'parts': [
            {'text': prompt},
            {
              'inlineData': {
                'mimeType': 'image/jpeg',
                'data': base64Encode(prepared),
              },
            },
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.2,
        'thinkingConfig': {'thinkingBudget': 0},
        'responseMimeType': 'application/json',
        'responseSchema': {
          'type': 'OBJECT',
          'properties': {
            'isClothing': {'type': 'BOOLEAN'},
            'isWorn': {'type': 'BOOLEAN'},
            'category': {
              'type': 'STRING',
              'enum': [for (final c in ClothingCategory.values) c.name],
            },
            'subtype': {
              'type': 'STRING',
              'enum': [for (final s in ClothingSubtype.values) s.name],
            },
            'color': {'type': 'STRING'},
            'pattern': {
              'type': 'STRING',
              'enum': [for (final p in ClothingPattern.values) p.name],
            },
            'styleTags': {
              'type': 'ARRAY',
              'items': {'type': 'STRING'},
            },
            'seasons': {
              'type': 'ARRAY',
              'items': {
                'type': 'STRING',
                'enum': [for (final s in Season.values) s.name],
              },
            },
            'garmentDescription': {'type': 'STRING'},
            'box2d': {
              'type': 'ARRAY',
              'items': {'type': 'INTEGER'},
            },
            'confidence': {'type': 'NUMBER'},
          },
          'required': [
            'isClothing',
            'category',
            'subtype',
            'color',
            'pattern',
            'seasons',
            'garmentDescription',
            'confidence',
          ],
        },
      },
    };

    final res = await _postWithFallback(body);

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final text = _extractText(decoded);
    if (text == null || text.isEmpty) {
      throw AiException('Gemini returned an empty analysis.');
    }
    return parseClothingAnalysis(text);
  }

  /// Langkah 2: Deteksi skin tone & undertone dari selfie (tidak menyimpan foto wajah).
  Future<SkinToneAnalysis> detectSkinTone(Uint8List selfie) async {
    _ensureConfigured();
    final prepared = await compute(preparePhotoForAiTask, selfie);

    final paletteLines = [
      for (var i = 0; i < skinTones.length; i++)
        '$i: ${skinTones[i].name} (${_colorHex(skinTones[i].color)})',
    ].join(', ');

    final prompt = '''
You are a personal colour analyst for WearWhat.
Examine the person's facial skin (cheeks and forehead, correcting for warm indoor or cool shadow lighting cast) and match it to the closest skin tone index:
$paletteLines

Return strict JSON matching the schema:
- faceFound: false only if no human face is clearly visible.
- toneIndex: closest integer 0..5 from the palette above.
- undertone: one of warm, cool, neutral.
- flatteringColors: 3 to 5 clothing colour names (e.g. "olive", "cream", "navy", "terracotta") that flatter this skin tone and undertone.
- note: 1 short, friendly sentence explaining why this tone and those colours suit them.
- confidence: 0.0 to 1.0.
''';

    final body = {
      'contents': [
        {
          'parts': [
            {'text': prompt},
            {
              'inlineData': {
                'mimeType': 'image/jpeg',
                'data': base64Encode(prepared),
              },
            },
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.2,
        'thinkingConfig': {'thinkingBudget': 0},
        'responseMimeType': 'application/json',
        'responseSchema': {
          'type': 'OBJECT',
          'properties': {
            'faceFound': {'type': 'BOOLEAN'},
            'toneIndex': {'type': 'INTEGER'},
            'undertone': {
              'type': 'STRING',
              'enum': ['warm', 'cool', 'neutral'],
            },
            'flatteringColors': {
              'type': 'ARRAY',
              'items': {'type': 'STRING'},
            },
            'note': {'type': 'STRING'},
            'confidence': {'type': 'NUMBER'},
          },
          'required': ['faceFound', 'toneIndex', 'note'],
        },
      },
    };

    final res = await _postWithFallback(body);
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final text = _extractText(decoded);
    if (text == null || text.isEmpty) {
      throw AiException('Gemini returned an empty skin tone analysis.');
    }
    return parseSkinToneAnalysis(text);
  }

  /// Langkah 3: Rekomendasi outfit terpersonalisasi berdasarkan lemari, cuaca, skin tone, dan prompt user.
  Future<OutfitSuggestion> suggestOutfit({
    required List<ClothingItem> wardrobe,
    required UserProfile user,
    CurrentWeather? weather,
    String request = '',
    List<Set<String>> avoid = const [],
    DayActivity? activity,
  }) async {
    _ensureConfigured();
    final available = wardrobe.where((i) => !i.cooldown).toList();
    if (available.isEmpty) {
      throw AiException(
        'No available clothes (all items are currently on laundry cooldown).',
      );
    }

    final tone = skinTones[user.skinTone.clamp(0, skinTones.length - 1)];
    final ageNote = user.age > 0 ? ', age ${user.age}' : '';
    final paletteLine =
        'undertone ${user.undertone.label.toLowerCase()}. '
        'Prefer these colours: ${paletteNames(user.undertone).join(', ')}. '
        'Avoid these colours: ${avoidNames(user.undertone).join(', ')}.';
    final bodyNote = user.heightCm > 0 && user.weightKg > 0
        ? ', ${user.heightCm} cm, ${user.weightKg} kg'
        : '';
    final weatherLine = weather == null
        ? 'unknown'
        : '${weather.temperature.round()}°C, feels ${weather.feelsLike.round()}°C, '
              '${weather.description} (${weather.condition}) in ${weather.city}';

    final wardrobeLines = [
      for (final item in available)
        '${item.id} | ${item.category.name} | ${item.subtype?.name ?? '-'} | '
            '${_colorHex(item.color)} | ${item.pattern.name} | '
            '${item.styleTags.isEmpty ? '-' : item.styleTags.join(',')} | '
            '${item.seasons.isEmpty ? '-' : [for (final s in item.seasons) s.name].join(',')}',
    ].join('\n');

    final avoidLines = avoid.isEmpty
        ? 'none'
        : [
            for (final combo in avoid)
              (combo.toList()..sort()).join(', '),
          ].join(' ; ');

    final requestText = request.trim().isEmpty
        ? 'no specific request — pick a great everyday look'
        : request.trim();

    // Aktivitas hari itu; kosong (tanpa baris) bila user tidak menandainya.
    final dayLine = switch (activity) {
      null => '',
      DayActivity.classes =>
        '\nDay activity: Class. Smart casual, comfortable for sitting and walking.',
      DayActivity.work =>
        '\nDay activity: Work. Neat, office-appropriate, comfortable for a full day.',
      DayActivity.date =>
        '\nDay activity: Date. Stylish and attractive, yet comfortable and not overdressed.',
      DayActivity.gym =>
        '\nDay activity: Gym. Sporty, breathable, comfortable clothes for movement.',
      DayActivity.formal =>
        '\nDay activity: Formal event. Polished, formal, and well-tailored.',
      DayActivity.casual =>
        '\nDay activity: Casual. Relaxed, easy everyday comfort.',
    };

    final prompt = '''
You are the personal AI wardrobe stylist for WearWhat.
User profile: ${user.gender.label}$ageNote$bodyNote, skin tone ${tone.name} (${_colorHex(tone.color)}), $paletteLine Prioritise garment colours that flatter this skin tone.
Current weather: $weatherLine
User request: $requestText$dayLine

Styling rules:
- Use ONLY item IDs from the available wardrobe list below. Never invent IDs.
- Match each slot's category: topId -> top, bottomId -> bottom, outerId -> outer, shoesId -> shoes, hatId -> hat, accessoryId -> accessory.
- Leave unused optional slots (outerId, hatId, accessoryId) as "".
- Include an outerId ONLY if feels-like temperature is below 24°C, condition is Rain/Drizzle/Thunderstorm, or the user request explicitly asks for an outer/jacket/blazer/coat/cardigan/layering.
- Avoid heavy coats/sweaters/hoodies when feels-like temperature is >= 30°C unless requested.
- Follow the mood, colour, occasion, and season in the user request, and ensure harmonious colours.
- Hat and accessory are optional.
- Never repeat any exact outfit combination listed under Avoid: $avoidLines
- message: 1 to 2 friendly sentences explaining why this outfit works (briefly mention the weather and skin tone flattery).

Available wardrobe (id | category | subtype | color | pattern | styles | seasons):
$wardrobeLines
''';

    final body = {
      'contents': [
        {
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.9,
        'thinkingConfig': {'thinkingBudget': 0},
        'responseMimeType': 'application/json',
        'responseSchema': {
          'type': 'OBJECT',
          'properties': {
            'topId': {'type': 'STRING'},
            'bottomId': {'type': 'STRING'},
            'outerId': {'type': 'STRING'},
            'shoesId': {'type': 'STRING'},
            'hatId': {'type': 'STRING'},
            'accessoryId': {'type': 'STRING'},
            'message': {'type': 'STRING'},
          },
          'required': ['topId', 'bottomId', 'shoesId', 'message'],
        },
      },
    };

    final res = await _postWithFallback(
      body,
      perModelTimeout: const Duration(seconds: 20),
    );
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final text = _extractText(decoded);
    if (text == null || text.isEmpty) {
      throw AiException('Gemini returned an empty outfit suggestion.');
    }
    return parseOutfitSuggestion(text, wardrobe);
  }

  static String? _extractText(Map<String, dynamic> decoded) {
    final candidates = decoded['candidates'];
    if (candidates is! List || candidates.isEmpty) return null;
    final first = candidates.first;
    if (first is! Map<String, dynamic>) return null;
    final content = first['content'];
    if (content is! Map<String, dynamic>) return null;
    final parts = content['parts'];
    if (parts is! List) return null;
    for (final part in parts) {
      if (part is Map<String, dynamic> && part['text'] is String) {
        return part['text'] as String;
      }
    }
    return null;
  }

  static String _extractErrorMessage(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final err = decoded['error'];
        if (err is Map<String, dynamic> && err['message'] is String) {
          return 'Gemini error ($statusCode): ${err['message']}';
        }
      }
    } catch (_) {}
    return 'Gemini request failed ($statusCode).';
  }
}
