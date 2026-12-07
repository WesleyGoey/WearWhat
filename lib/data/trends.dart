import 'package:flutter/foundation.dart';

import 'models.dart';
import 'supabase_config.dart';

/// Tren fashion satu bulan: dari tabel "trends", atau [seedTrends] bila belum ada.
class Trend {
  const Trend({
    required this.name,
    required this.description,
    required this.keyPieces,
    required this.styleTags,
    required this.colors,
    required this.sources,
  });

  final String name;
  final String description;
  final List<String> keyPieces;

  /// Tag lowercase, dicocokkan dengan ClothingItem.styleTags.
  final Set<String> styleTags;
  final List<String> colors;
  final List<String> sources;

  factory Trend.fromRow(Map<String, dynamic> r) => Trend(
    name: r['name'] as String,
    description: (r['description'] as String?) ?? '',
    keyPieces: _strings(r['key_pieces']),
    styleTags: {for (final t in _strings(r['style_tags'])) t.toLowerCase()},
    colors: _strings(r['colors']),
    sources: _strings(r['sources']),
  );

  static List<String> _strings(Object? v) => [
    for (final e in (v as List? ?? const [])) e.toString(),
  ];
}


class TrendRepository {
  TrendRepository._();

  /// Tren bulan terbaru. Tabel kosong, belum dibuat, atau offline -> [seedTrends].
  static Future<List<Trend>> fetch() async {
    try {
      final latest = await supabase
          .from('trends')
          .select('month')
          .order('month', ascending: false)
          .limit(1);
      if (latest.isEmpty) return seedTrends;
      final rows = await supabase
          .from('trends')
          .select()
          .eq('month', latest.first['month'] as String)
          .order('name');
      if (rows.isEmpty) return seedTrends;
      return [for (final r in rows) Trend.fromRow(r)];
    } catch (e) {
      // Belum login, tabel belum dibuat, atau tidak ada koneksi.
      debugPrint('Trends fallback to seed: $e');
      return seedTrends;
    }
  }
}


/// Proporsi baju di lemari yang styleTags-nya beririsan dengan tren (0..1).
// shortcut: abaikan warna; kecocokan bergantung pada tag AI, naikkan dengan jarak warna bila tag sering meleset.
double trendMatch(Trend t, List<ClothingItem> wardrobe) {
  if (wardrobe.isEmpty) return 0;
  final hits = wardrobe
      .where((i) => i.styleTags.any((s) => t.styleTags.contains(s.toLowerCase())))
      .length;
  return hits / wardrobe.length;
}


/// Tren bawaan dipakai sebelum Edge Function refresh-trends dipasang.
const seedTrends = <Trend>[
  Trend(
    name: 'Dark Academia',
    description:
        'Scholarly, muted tones: tweed, knits, and structured layers inspired by old campuses.',
    keyPieces: ['Tweed blazer', 'Knit vest', 'Pleated trousers', 'Oxford shoes'],
    styleTags: {'formal', 'smart_casual', 'vintage'},
    colors: ['#3B2F2A', '#6B4F3A', '#1F2D2A', '#C9B79C'],
    sources: [],
  ),
  Trend(
    name: 'Goth',
    description:
        'Dramatic black layers, lace, and leather with a moody, romantic edge.',
    keyPieces: ['Leather jacket', 'Band tee', 'Combat boots', 'Layered skirt'],
    styleTags: {'edgy', 'streetwear'},
    colors: ['#0B0B0C', '#2A2A2E', '#4B0F1F', '#6E6E78'],
    sources: [],
  ),
  Trend(
    name: 'Coquette',
    description:
        'Soft, girly romance: bows, lace, pastels, and delicate details.',
    keyPieces: ['Bow blouse', 'Lace cardigan', 'Mary Janes', 'Mini skirt'],
    styleTags: {'romantic', 'feminine'},
    colors: ['#F4C2C2', '#FFF0F5', '#E8B4BC', '#FFFFFF'],
    sources: [],
  ),
  Trend(
    name: 'Skena',
    description:
        'Indie scene look: slim fits, graphic tees, and retro sneakers.',
    keyPieces: ['Graphic tee', 'Slim jeans', 'Retro sneakers', 'Bucket hat'],
    styleTags: {'streetwear', 'casual'},
    colors: ['#1C1C1E', '#D8D2C4', '#5C6B73', '#A4161A'],
    sources: [],
  ),
  Trend(
    name: 'Emo',
    description:
        'Expressive dark look: band tees, skinny black jeans, and checkered accents.',
    keyPieces: ['Band tee', 'Skinny black jeans', 'Checkered scarf', 'Chunky sneakers'],
    styleTags: {'grunge', 'edgy'},
    colors: ['#111111', '#8B0000', '#C0C0C0', '#2F2F2F'],
    sources: [],
  ),
  Trend(
    name: 'Quiet Luxury',
    description:
        'Understated, high-quality neutrals with no visible logos.',
    keyPieces: ['Cashmere knit', 'Tailored trousers', 'Leather loafers', 'Structured tote'],
    styleTags: {'minimalist', 'smart_casual'},
    colors: ['#D8CBB5', '#8C7B6B', '#F2EDE3', '#4E4A44'],
    sources: [],
  ),
  Trend(
    name: 'Y2K',
    description:
        'Playful early-2000s revival: low-rise denim, metallic tones, and crop tops.',
    keyPieces: ['Low-rise jeans', 'Crop top', 'Platform sneakers', 'Mini bag'],
    styleTags: {'casual', 'sporty'},
    colors: ['#C0C0C0', '#FF6EC7', '#3A86FF', '#F4F4F4'],
    sources: [],
  ),
  Trend(
    name: 'Gorpcore',
    description:
        'Outdoor gear worn in the city: technical shells, fleece, and trail shoes.',
    keyPieces: ['Shell jacket', 'Fleece pullover', 'Cargo pants', 'Trail sneakers'],
    styleTags: {'sporty', 'outdoor'},
    colors: ['#3E4A3D', '#7A6A4F', '#1B1F24', '#D9A441'],
    sources: [],
  ),
];
