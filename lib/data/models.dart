import 'package:flutter/material.dart';


enum ClothingCategory {
  top('Top'),
  bottom('Bottom'),
  outer('Outer'),
  shoes('Shoes'),
  hat('Hat'),
  accessory('Accessories');


  const ClothingCategory(this.label);
  final String label;
}


enum ClothingSubtype {
  // Atasan (Top)
  tshirt('T-Shirt', ClothingCategory.top),
  shirt('Shirt', ClothingCategory.top),
  polo('Polo', ClothingCategory.top),
  hoodie('Hoodie', ClothingCategory.top),
  sweater('Sweater', ClothingCategory.top),
  tankTop('Tank Top', ClothingCategory.top),
  blouse('Blouse', ClothingCategory.top),
  // Bawahan (Bottom)
  jeans('Jeans', ClothingCategory.bottom),
  trousers('Trousers', ClothingCategory.bottom),
  shorts('Shorts', ClothingCategory.bottom),
  skirt('Skirt', ClothingCategory.bottom),
  // Luaran (Outer)
  jacket('Jacket', ClothingCategory.outer),
  blazer('Blazer', ClothingCategory.outer),
  cardigan('Cardigan', ClothingCategory.outer),
  coat('Coat', ClothingCategory.outer),
  // Sepatu (Shoes)
  sneakers('Sneakers', ClothingCategory.shoes),
  loafers('Loafers', ClothingCategory.shoes),
  boots('Boots', ClothingCategory.shoes),
  sandals('Sandals', ClothingCategory.shoes),
  // Topi (Hat)
  cap('Cap', ClothingCategory.hat),
  beanie('Beanie', ClothingCategory.hat),
  bucketHat('Bucket Hat', ClothingCategory.hat),
  // Aksesoris
  bag('Bag', ClothingCategory.accessory),
  watch('Watch', ClothingCategory.accessory),
  belt('Belt', ClothingCategory.accessory),
  glasses('Glasses', ClothingCategory.accessory),
  jewelry('Jewelry', ClothingCategory.accessory);


  const ClothingSubtype(this.label, this.category);
  final String label;
  final ClothingCategory category;


  static List<ClothingSubtype> forCategory(ClothingCategory c) => [
    for (final s in values)
      if (s.category == c) s,
  ];


  static ClothingSubtype defaultFor(ClothingCategory c) => switch (c) {
    ClothingCategory.top => tshirt,
    ClothingCategory.bottom => trousers,
    ClothingCategory.outer => jacket,
    ClothingCategory.shoes => sneakers,
    ClothingCategory.hat => cap,
    ClothingCategory.accessory => bag,
  };


  /// Cocokkan nama subtype secara fleksibel (camelCase, snake_case, kebab-case, spasi).
  static ClothingSubtype? tryParse(String? raw) {
    if (raw == null) return null;
    final normalized = raw.trim().toLowerCase().replaceAll(RegExp(r'[-_\s]+'), '');
    if (normalized.isEmpty) return null;
    for (final s in values) {
      if (s.name.toLowerCase() == normalized) return s;
    }
    return null;
  }
}


enum ClothingPattern {
  solid('Solid'),
  striped('Striped'),
  plaid('Plaid'),
  graphic('Graphic');


  const ClothingPattern(this.label);
  final String label;


  static ClothingPattern tryParse(String? raw) {
    if (raw == null) return solid;
    final normalized = raw.trim().toLowerCase();
    for (final p in values) {
      if (p.name == normalized) return p;
    }
    return solid;
  }
}


enum Season {
  spring('Spring', Icons.local_florist_outlined),
  summer('Summer', Icons.wb_sunny_outlined),
  autumn('Autumn', Icons.eco_outlined),
  winter('Winter', Icons.ac_unit),
  rainy('Rainy', Icons.umbrella_outlined);


  const Season(this.label, this.icon);
  final String label;
  final IconData icon;
}


enum Gender {
  male('Male'),
  female('Female'),
  preferNot('Prefer not to say');


  const Gender(this.label);
  final String label;
}


/// Undertone kulit: warm (kekuningan), cool (kemerahan/kebiruan), neutral.
enum Undertone {
  warm('Warm'),
  cool('Cool'),
  neutral('Neutral');


  const Undertone(this.label);
  final String label;


  /// Parser aman: nilai null, kosong, atau aneh jatuh ke neutral.
  static Undertone fromName(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    return values.where((u) => u.name == normalized).firstOrNull ??
        Undertone.neutral;
  }
}


/// Aktivitas yang user tandai pada satu hari di kalender (dipakai AI Stylist).
enum DayActivity {
  classes('Class'),
  work('Work'),
  date('Date'),
  gym('Gym'),
  formal('Formal event'),
  casual('Casual');


  const DayActivity(this.label);
  final String label;


  /// Aman untuk nilai null/tidak dikenal -> null.
  static DayActivity? tryParse(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return null;
    return values.where((a) => a.name.toLowerCase() == normalized).firstOrNull;
  }
}


class SkinTone {
  const SkinTone(this.name, this.color);
  final String name;
  final Color color;
}


const skinTones = [
  SkinTone('Fair', Color(0xFFF6DCC8)),
  SkinTone('Light', Color(0xFFEBC09A)),
  SkinTone('Medium', Color(0xFFC98B5E)),
  SkinTone('Tan', Color(0xFFA86B43)),
  SkinTone('Brown', Color(0xFF7E4A2B)),
  SkinTone('Deep', Color(0xFF4A2C1C)),
];


class ClothingItem {
  ClothingItem({
    required this.id,
    required this.category,
    required this.color,
    this.name,
    this.subtype,
    this.pattern = ClothingPattern.solid,
    Set<String>? styleTags,
    Set<Season>? seasons,
    this.worn = 0,
    this.lastWorn,
    this.cooldown = false,
    this.photoPath,
    this.photoUrl,
  }) : styleTags = styleTags ?? {},
       seasons = seasons ?? {};


  final String id;

  /// Nama dari pengguna, misalnya "Kaos putih favorit". Boleh kosong.
  String? name;
  ClothingCategory category;
  ClothingSubtype? subtype;
  ClothingPattern pattern;
  Set<String> styleTags;
  Color color;
  Set<Season> seasons;
  int worn;
  DateTime? lastWorn;
  bool cooldown;


  /// Lokasi foto di bucket Storage, misalnya `user-id/id-baju.jpg`.
  String? photoPath;


  /// Link sementara (signed URL) untuk menampilkan foto. Tidak disimpan ke database.
  String? photoUrl;


  /// Nama tampilan untuk UI (jenis spesifik bila dikenali, atau nama kategori).
  String get displayName {
    final n = name?.trim();
    if (n != null && n.isNotEmpty) return n;
    return subtype?.label ?? category.label;
  }
}


class Outfit {
  Outfit({
    required this.id,
    required this.name,
    required this.items,
    this.lastWornOn,
  });


  final String id;
  String name;


  /// Tanggal terakhir outfit ditandai Mark as Worn.
  DateTime? lastWornOn;


  /// Kategori -> id ClothingItem.
  Map<ClothingCategory, String> items;
}


class UserProfile {
  UserProfile({
    this.name = '',
    this.age = 0,
    this.gender = Gender.male,
    this.skinTone = 2,
    this.undertone = Undertone.neutral,
    this.heightCm = 0,
    this.weightKg = 0,
  });


  String name;
  int age;
  Gender gender;


  /// Index ke [skinTones].
  int skinTone;

  /// Hasil deteksi dari selfie; neutral bila belum ada.
  Undertone undertone;
  /// Tinggi badan (cm) dan berat badan (kg). 0 = belum diisi.
  int heightCm;
  int weightKg;
}


// Helper tanggal sederhana (tanpa package intl).
const weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const weekdayLong = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const monthShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const monthLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];


DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);


/// Contoh: "Fri, 23 Oct".
String fmtDay(DateTime d) =>
    '${weekdayShort[d.weekday - 1]}, ${d.day} ${monthShort[d.month - 1]}';


/// Contoh: "Friday, 23 October".
String fmtDayLong(DateTime d) =>
    '${weekdayLong[d.weekday - 1]}, ${d.day} ${monthLong[d.month - 1]}';
