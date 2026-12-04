import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'ai_config.dart';
import 'image_processor.dart';
import 'models.dart';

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

  /// Bounding box `[ymin, xmin, ymax, xmax]` dalam skala 0..1000.
  final List<int>? box2d;
}

ClothingAnalysis parseClothingAnalysis(String jsonText) {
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
        ? 'Identify the primary/central garment in the photo (if worn by a person, prioritize the main upper garment unless clearly showcasing shoes, pants, hat, or outer layer).'
        : 'Specifically isolate and analyze the "${focusCategory.name}" (${focusCategory.label}) item visible in the photo.';

    final prompt = '''
You are a fashion computer-vision assistant for WearWhat.
$focusHint

Return strict JSON matching the schema:
- isClothing: false only if there is no clothing/footwear/hat at all in the image.
- category: one of top, bottom, outer, shoes, hat.
- subtype: closest match from [tshirt, shirt, polo, hoodie, sweater, tankTop, blouse, jeans, trousers, shorts, skirt, jacket, blazer, cardigan, coat, sneakers, loafers, boots, sandals, cap, beanie, bucketHat].
- color: hex #RRGGBB representing the TRUE base fabric color of the target garment ONLY (ignore skin, hands, room background, and warm/cool lighting cast).
- pattern: one of solid, striped, plaid, graphic.
- styleTags: 1 to 4 concise lowercase tags (e.g. casual, sporty, formal, smart_casual, streetwear, minimalist).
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
