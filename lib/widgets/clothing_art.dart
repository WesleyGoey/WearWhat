import 'package:flutter/material.dart';

import '../data/models.dart';
import '../theme/app_colors.dart';
import 'item_image.dart';

/// Ilustrasi vektor 2D pakaian berdasarkan kategori, subtype, pola, dan warna.
class ClothingArt extends StatelessWidget {
  const ClothingArt({
    super.key,
    required this.category,
    required this.color,
    this.subtype,
    this.pattern = ClothingPattern.solid,
    this.size = 64,
    this.animated = false,
  });

  ClothingArt.fromItem(
    ClothingItem item, {
    super.key,
    this.size = 64,
    this.animated = false,
  }) : category = item.category,
       color = item.color,
       subtype = item.subtype,
       pattern = item.pattern;

  final ClothingCategory category;
  final ClothingSubtype? subtype;
  final ClothingPattern pattern;
  final Color color;
  final double size;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    Widget art = TweenAnimationBuilder<Color?>(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      tween: ColorTween(end: color),
      builder: (context, animatedColor, _) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _ClothingPainter(
            category: category,
            subtype: subtype,
            pattern: pattern,
            color: animatedColor ?? color,
          ),
        ),
      ),
    );
    if (animated) {
      art = GentleFloat(child: art);
    }
    return art;
  }
}

/// Outfit disusun vertikal: topi & aksesoris, atasan & outer berdampingan,
/// bawahan, sepatu.
class OutfitArt extends StatelessWidget {
  const OutfitArt({
    super.key,
    required this.items,
    this.height = 160,
    this.animated = false,
  });

  final List<ClothingItem> items;
  final double height;
  final bool animated;

  ClothingItem? _find(ClothingCategory c) =>
      items.where((i) => i.category == c).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final hat = _find(ClothingCategory.hat);
    final accessory = _find(ClothingCategory.accessory);
    final top = _find(ClothingCategory.top);
    final outer = _find(ClothingCategory.outer);
    final bottom = _find(ClothingCategory.bottom);
    final shoes = _find(ClothingCategory.shoes);
    final h = height;
    // Outer diletakkan di samping atasan supaya tidak saling menumpuk.
    final upper = [top, outer].whereType<ClothingItem>().toList();
    final upperSize = upper.length > 1 ? h * .27 : h * .31;
    final head = [hat, accessory].whereType<ClothingItem>().toList();
    Widget content = SizedBox(
      height: h,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (head.isNotEmpty)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final i in head) ItemImage(item: i, size: h * .17),
              ],
            ),
          if (upper.isNotEmpty)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final i in upper) ItemImage(item: i, size: upperSize),
              ],
            ),
          if (bottom != null) ItemImage(item: bottom, size: h * .31),
          if (shoes != null)
            if (shoes.photoUrl != null)
              ItemImage(item: shoes, size: h * .18)
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClothingArt.fromItem(shoes, size: h * .14),
                  ClothingArt.fromItem(shoes, size: h * .14),
                ],
              ),
        ],
      ),
    );
    if (animated) {
      content = GentleFloat(child: content);
    }
    return content;
  }
}

/// Animasi melayang halus untuk tampilan detail agar tetap ringan di HP.
class GentleFloat extends StatefulWidget {
  const GentleFloat({super.key, required this.child});

  final Widget child;

  @override
  State<GentleFloat> createState() => _GentleFloatState();
}

class _GentleFloatState extends State<GentleFloat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curve;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _curve = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (disabled && _controller.isAnimating) {
      _controller.stop();
    } else if (!disabled && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) {
        final t = _curve.value - 0.5; // -0.5 .. +0.5
        return Transform.translate(
          offset: Offset(0, t * 6),
          child: Transform.rotate(angle: t * 0.025, child: child),
        );
      },
      child: widget.child,
    );
  }
}

/// Pilih warna latar kartu yang kontras dengan warna baju supaya baju selalu jelas terlihat:
/// baju terang/putih memakai latar arang gelap; baju gelap/sedang memakai kertas krem.
Color adaptiveCardColor(Color garmentColor, {bool dimmed = false}) {
  final isLightGarment = HSLColor.fromColor(garmentColor).lightness > 0.72;
  if (dimmed) {
    return isLightGarment
        ? const Color(0xFF1F1E1C)
        : const Color(0xFF7A7770);
  }
  return isLightGarment ? const Color(0xFF2B2A27) : AppColors.paper;
}

/// Kartu kertas krem tempat ilustrasi pakaian, dipakai di grid dan detail.
class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.selected = false,
    this.dimmed = false,
    this.badge,
    this.radius = 16,
    this.backgroundColor,
    this.onTap,
  });

  final Widget child;
  final bool selected;
  final bool dimmed;
  final Widget? badge;
  final double radius;
  final Color? backgroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg =
        backgroundColor ?? (dimmed ? const Color(0xFF7A7770) : AppColors.paper);
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(radius),
              border: selected
                  ? Border.all(color: AppColors.gold, width: 2.5)
                  : (backgroundColor != null
                        ? Border.all(color: AppColors.borderSubtle)
                        : null),
            ),
            alignment: Alignment.center,
            child: Opacity(opacity: dimmed ? .55 : 1, child: child),
          ),
          if (selected)
            const Positioned(
              top: 6,
              right: 6,
              child: CircleAvatar(
                radius: 11,
                backgroundColor: AppColors.gold,
                child: Icon(Icons.check, size: 14, color: AppColors.bgBase),
              ),
            ),
          if (badge != null) Positioned(left: 6, bottom: 6, child: badge!),
        ],
      ),
    );
  }
}

class _ClothingPainter extends CustomPainter {
  _ClothingPainter({
    required this.category,
    required this.subtype,
    required this.pattern,
    required this.color,
  });

  final ClothingCategory category;
  final ClothingSubtype? subtype;
  final ClothingPattern pattern;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width, size.height);

    final hsl = HSLColor.fromColor(color);
    final isDark = hsl.lightness < 0.22;
    final outlineColor = isDark
        ? Color.lerp(color, Colors.white, 0.28)!
        : Color.lerp(color, Colors.black, 0.36)!;
    final detailColor = isDark
        ? Color.lerp(color, Colors.white, 0.22)!
        : Color.lerp(color, Colors.black, 0.26)!;
    final shadowColor = isDark
        ? Colors.black.withValues(alpha: 0.35)
        : Color.lerp(color, Colors.black, 0.18)!.withValues(alpha: 0.42);
    final highlightColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Color.lerp(color, Colors.white, 0.38)!.withValues(alpha: 0.40);
    final soleColor = hsl.lightness > 0.78
        ? Color.lerp(color, Colors.black, 0.25)!
        : const Color(0xFFF7F5F0);

    final fill = Paint()..color = color;
    final outline = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = .022
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final detail = Paint()
      ..color = detailColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = .015
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final shadowFill = Paint()..color = shadowColor;
    final highlightFill = Paint()..color = highlightColor;
    final accentFill = Paint()..color = detailColor;

    final effective = subtype ?? ClothingSubtype.defaultFor(category);
    final mainPath = _buildMainPath(effective);

    // 1. Isi warna dasar
    canvas.drawPath(mainPath, fill);

    // 2. Klip di dalam siluet untuk bayangan, highlight, dan pola kain
    canvas.save();
    canvas.clipPath(mainPath);
    _drawShading(canvas, effective, shadowFill, highlightFill);
    _drawPattern(canvas, effective, pattern, hsl.lightness);
    canvas.restore();

    // 3. Garis tepi utama dan detail jahitan / kerah / kancing / sol
    canvas.drawPath(mainPath, outline);
    _drawDetails(canvas, effective, detail, accentFill, soleColor, outline);
  }

  Path _buildMainPath(ClothingSubtype st) {
    final p = Path();
    switch (st) {
      case ClothingSubtype.tshirt:
        p
          ..moveTo(.32, .18)
          ..lineTo(.41, .14)
          ..quadraticBezierTo(.5, .24, .59, .14)
          ..lineTo(.68, .18)
          ..lineTo(.9, .34)
          ..lineTo(.8, .47)
          ..lineTo(.72, .41)
          ..lineTo(.72, .86)
          ..lineTo(.28, .86)
          ..lineTo(.28, .41)
          ..lineTo(.2, .47)
          ..lineTo(.1, .34)
          ..close();
      case ClothingSubtype.polo:
        p
          ..moveTo(.32, .18)
          ..lineTo(.41, .13)
          ..quadraticBezierTo(.5, .20, .59, .13)
          ..lineTo(.68, .18)
          ..lineTo(.89, .34)
          ..lineTo(.79, .47)
          ..lineTo(.72, .41)
          ..lineTo(.72, .86)
          ..lineTo(.28, .86)
          ..lineTo(.28, .41)
          ..lineTo(.21, .47)
          ..lineTo(.11, .34)
          ..close();
      case ClothingSubtype.shirt:
        p
          ..moveTo(.32, .16)
          ..lineTo(.41, .12)
          ..quadraticBezierTo(.5, .19, .59, .12)
          ..lineTo(.68, .16)
          ..lineTo(.88, .32)
          ..lineTo(.92, .74)
          ..lineTo(.81, .76)
          ..lineTo(.73, .42)
          ..lineTo(.72, .88)
          ..quadraticBezierTo(.5, .91, .28, .88)
          ..lineTo(.27, .42)
          ..lineTo(.19, .76)
          ..lineTo(.08, .74)
          ..lineTo(.12, .32)
          ..close();
      case ClothingSubtype.hoodie:
        p
          ..moveTo(.32, .20)
          ..quadraticBezierTo(.35, .07, .5, .07)
          ..quadraticBezierTo(.65, .07, .68, .20)
          ..lineTo(.86, .33)
          ..lineTo(.90, .76)
          ..lineTo(.79, .78)
          ..lineTo(.73, .44)
          ..lineTo(.73, .88)
          ..lineTo(.27, .88)
          ..lineTo(.27, .44)
          ..lineTo(.21, .78)
          ..lineTo(.10, .76)
          ..lineTo(.14, .33)
          ..close();
      case ClothingSubtype.sweater:
        p
          ..moveTo(.32, .18)
          ..lineTo(.40, .14)
          ..quadraticBezierTo(.5, .22, .60, .14)
          ..lineTo(.68, .18)
          ..lineTo(.87, .33)
          ..lineTo(.91, .77)
          ..lineTo(.80, .79)
          ..lineTo(.73, .43)
          ..lineTo(.73, .87)
          ..lineTo(.27, .87)
          ..lineTo(.27, .43)
          ..lineTo(.20, .79)
          ..lineTo(.09, .77)
          ..lineTo(.13, .33)
          ..close();
      case ClothingSubtype.tankTop:
        p
          ..moveTo(.33, .14)
          ..lineTo(.40, .14)
          ..quadraticBezierTo(.5, .30, .60, .14)
          ..lineTo(.67, .14)
          ..quadraticBezierTo(.66, .38, .73, .44)
          ..lineTo(.73, .86)
          ..lineTo(.27, .86)
          ..lineTo(.27, .44)
          ..quadraticBezierTo(.34, .38, .33, .14)
          ..close();
      case ClothingSubtype.blouse:
        p
          ..moveTo(.33, .17)
          ..lineTo(.42, .14)
          ..lineTo(.50, .27)
          ..lineTo(.58, .14)
          ..lineTo(.67, .17)
          ..quadraticBezierTo(.84, .26, .88, .50)
          ..lineTo(.76, .54)
          ..lineTo(.71, .42)
          ..quadraticBezierTo(.75, .68, .77, .86)
          ..quadraticBezierTo(.50, .90, .23, .86)
          ..quadraticBezierTo(.25, .68, .29, .42)
          ..lineTo(.24, .54)
          ..lineTo(.12, .50)
          ..quadraticBezierTo(.16, .26, .33, .17)
          ..close();
      case ClothingSubtype.jeans:
        p
          ..moveTo(.30, .09)
          ..lineTo(.70, .09)
          ..lineTo(.75, .92)
          ..lineTo(.57, .92)
          ..lineTo(.50, .37)
          ..lineTo(.43, .92)
          ..lineTo(.25, .92)
          ..close();
      case ClothingSubtype.trousers:
        p
          ..moveTo(.31, .09)
          ..lineTo(.69, .09)
          ..lineTo(.73, .92)
          ..lineTo(.56, .92)
          ..lineTo(.50, .35)
          ..lineTo(.44, .92)
          ..lineTo(.27, .92)
          ..close();
      case ClothingSubtype.shorts:
        p
          ..moveTo(.28, .18)
          ..lineTo(.72, .18)
          ..lineTo(.78, .66)
          ..lineTo(.56, .66)
          ..lineTo(.50, .44)
          ..lineTo(.44, .66)
          ..lineTo(.22, .66)
          ..close();
      case ClothingSubtype.skirt:
        p
          ..moveTo(.33, .14)
          ..lineTo(.67, .14)
          ..quadraticBezierTo(.77, .52, .84, .82)
          ..quadraticBezierTo(.50, .88, .16, .82)
          ..quadraticBezierTo(.23, .52, .33, .14)
          ..close();
      case ClothingSubtype.jacket:
        p
          ..moveTo(.31, .14)
          ..lineTo(.41, .10)
          ..lineTo(.50, .18)
          ..lineTo(.59, .10)
          ..lineTo(.69, .14)
          ..lineTo(.86, .29)
          ..lineTo(.91, .78)
          ..lineTo(.79, .80)
          ..lineTo(.73, .42)
          ..lineTo(.73, .87)
          ..lineTo(.27, .87)
          ..lineTo(.27, .42)
          ..lineTo(.21, .80)
          ..lineTo(.09, .78)
          ..lineTo(.14, .29)
          ..close();
      case ClothingSubtype.blazer:
        p
          ..moveTo(.31, .13)
          ..lineTo(.42, .10)
          ..lineTo(.50, .38)
          ..lineTo(.58, .10)
          ..lineTo(.69, .13)
          ..lineTo(.85, .28)
          ..lineTo(.90, .82)
          ..lineTo(.78, .84)
          ..lineTo(.72, .42)
          ..lineTo(.74, .89)
          ..lineTo(.26, .89)
          ..lineTo(.28, .42)
          ..lineTo(.22, .84)
          ..lineTo(.10, .82)
          ..lineTo(.15, .28)
          ..close();
      case ClothingSubtype.cardigan:
        p
          ..moveTo(.32, .14)
          ..lineTo(.41, .11)
          ..lineTo(.50, .34)
          ..lineTo(.59, .11)
          ..lineTo(.68, .14)
          ..lineTo(.85, .29)
          ..lineTo(.89, .80)
          ..lineTo(.78, .82)
          ..lineTo(.72, .42)
          ..lineTo(.72, .89)
          ..lineTo(.28, .89)
          ..lineTo(.28, .42)
          ..lineTo(.22, .82)
          ..lineTo(.11, .80)
          ..lineTo(.15, .29)
          ..close();
      case ClothingSubtype.coat:
        p
          ..moveTo(.31, .11)
          ..lineTo(.42, .08)
          ..lineTo(.50, .28)
          ..lineTo(.58, .08)
          ..lineTo(.69, .11)
          ..lineTo(.85, .25)
          ..lineTo(.90, .84)
          ..lineTo(.79, .86)
          ..lineTo(.73, .42)
          ..lineTo(.77, .93)
          ..lineTo(.23, .93)
          ..lineTo(.27, .42)
          ..lineTo(.21, .86)
          ..lineTo(.10, .84)
          ..lineTo(.15, .25)
          ..close();
      case ClothingSubtype.sneakers:
        p
          ..moveTo(.10, .70)
          ..lineTo(.10, .42)
          ..quadraticBezierTo(.25, .38, .36, .46)
          ..lineTo(.58, .54)
          ..quadraticBezierTo(.88, .56, .92, .70)
          ..close();
      case ClothingSubtype.loafers:
        p
          ..moveTo(.12, .72)
          ..lineTo(.12, .48)
          ..quadraticBezierTo(.26, .45, .36, .54)
          ..quadraticBezierTo(.52, .60, .66, .56)
          ..quadraticBezierTo(.88, .57, .92, .72)
          ..close();
      case ClothingSubtype.boots:
        p
          ..moveTo(.16, .74)
          ..lineTo(.18, .22)
          ..lineTo(.40, .22)
          ..lineTo(.44, .48)
          ..lineTo(.62, .56)
          ..quadraticBezierTo(.88, .58, .90, .74)
          ..close();
      case ClothingSubtype.sandals:
        p
          ..moveTo(.10, .70)
          ..lineTo(.10, .62)
          ..quadraticBezierTo(.50, .65, .90, .62)
          ..quadraticBezierTo(.92, .70, .88, .72)
          ..lineTo(.12, .72)
          ..close();
      case ClothingSubtype.cap:
        p
          ..moveTo(.15, .64)
          ..quadraticBezierTo(.18, .26, .50, .26)
          ..quadraticBezierTo(.80, .28, .80, .60)
          ..lineTo(.96, .65)
          ..quadraticBezierTo(.90, .73, .68, .70)
          ..lineTo(.15, .67)
          ..close();
      case ClothingSubtype.beanie:
        p
          ..moveTo(.20, .70)
          ..quadraticBezierTo(.20, .24, .50, .24)
          ..quadraticBezierTo(.80, .24, .80, .70)
          ..close();
      case ClothingSubtype.bucketHat:
        p
          ..moveTo(.28, .30)
          ..quadraticBezierTo(.50, .25, .72, .30)
          ..lineTo(.76, .56)
          ..lineTo(.92, .70)
          ..quadraticBezierTo(.50, .76, .08, .70)
          ..lineTo(.24, .56)
          ..close();
      case ClothingSubtype.bag:
        p.addRRect(RRect.fromLTRBR(.20, .40, .80, .84, const Radius.circular(.06)));
      case ClothingSubtype.watch:
        p
          ..addRRect(RRect.fromLTRBR(.40, .10, .60, .90, const Radius.circular(.04)))
          ..addOval(Rect.fromCircle(center: const Offset(.50, .50), radius: .19));
      case ClothingSubtype.belt:
        p.addRRect(RRect.fromLTRBR(.04, .44, .96, .57, const Radius.circular(.02)));
      case ClothingSubtype.glasses:
        p
          ..addOval(const Rect.fromLTRB(.08, .38, .44, .64))
          ..addOval(const Rect.fromLTRB(.56, .38, .92, .64))
          ..addRect(const Rect.fromLTRB(.43, .45, .57, .49));
      case ClothingSubtype.jewelry:
        p
          ..fillType = PathFillType.evenOdd
          ..addOval(const Rect.fromLTRB(.22, .18, .78, .74))
          ..addOval(const Rect.fromLTRB(.30, .26, .70, .66))
          ..addOval(Rect.fromCircle(center: const Offset(.50, .78), radius: .08));
    }
    return p;
  }

  void _drawShading(
    Canvas canvas,
    ClothingSubtype st,
    Paint shadowFill,
    Paint highlightFill,
  ) {
    // Bayangan sisi kanan/bawah + highlight halus di bahu/kiri
    if (st.category == ClothingCategory.top ||
        st.category == ClothingCategory.outer) {
      canvas.drawRect(const Rect.fromLTRB(.60, 0, 1, 1), shadowFill);
      canvas.drawRect(const Rect.fromLTRB(.24, .12, .42, .45), highlightFill);
    } else if (st.category == ClothingCategory.bottom) {
      canvas.drawRect(const Rect.fromLTRB(.54, 0, 1, 1), shadowFill);
      canvas.drawRect(const Rect.fromLTRB(.26, .12, .42, .60), highlightFill);
    } else if (st.category == ClothingCategory.hat ||
        st.category == ClothingCategory.accessory) {
      canvas.drawRect(const Rect.fromLTRB(.54, 0, 1, 1), shadowFill);
    }
  }

  void _drawPattern(
    Canvas canvas,
    ClothingSubtype st,
    ClothingPattern pat,
    double lightness,
  ) {
    if (pat == ClothingPattern.solid) return;

    final stripeColor = lightness > 0.55
        ? Colors.black.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: 0.18);
    final stripePaint = Paint()..color = stripeColor;

    switch (pat) {
      case ClothingPattern.solid:
        break;
      case ClothingPattern.striped:
        for (var y = .16; y < .92; y += .10) {
          canvas.drawRect(Rect.fromLTWH(0, y, 1, .035), stripePaint);
        }
      case ClothingPattern.plaid:
        for (var y = .14; y < .92; y += .14) {
          canvas.drawRect(Rect.fromLTWH(0, y, 1, .032), stripePaint);
        }
        for (var x = .14; x < .92; x += .14) {
          canvas.drawRect(Rect.fromLTWH(x, 0, .032, 1), stripePaint);
        }
      case ClothingPattern.graphic:
        if (st.category == ClothingCategory.top ||
            st.category == ClothingCategory.outer ||
            st.category == ClothingCategory.hat) {
          final cy = st.category == ClothingCategory.hat ? .46 : .48;
          final badge = Path()
            ..moveTo(.50, cy - .08)
            ..lineTo(.58, cy)
            ..lineTo(.50, cy + .08)
            ..lineTo(.42, cy)
            ..close();
          canvas.drawPath(badge, stripePaint);
        }
    }
  }

  void _drawDetails(
    Canvas canvas,
    ClothingSubtype st,
    Paint detail,
    Paint accentFill,
    Color soleColor,
    Paint outline,
  ) {
    switch (st) {
      case ClothingSubtype.tshirt:
        canvas.drawArc(
          const Rect.fromLTRB(.40, .11, .60, .24),
          0.15,
          2.84,
          false,
          detail,
        );
        canvas.drawLine(
          const Offset(.28, .81),
          const Offset(.72, .81),
          detail,
        );
      case ClothingSubtype.polo:
        // Kerah + placket 2 kancing
        canvas.drawLine(
          const Offset(.41, .13),
          const Offset(.46, .24),
          detail,
        );
        canvas.drawLine(
          const Offset(.59, .13),
          const Offset(.54, .24),
          detail,
        );
        canvas.drawLine(
          const Offset(.50, .20),
          const Offset(.50, .38),
          detail,
        );
        canvas.drawCircle(const Offset(.50, .26), .014, accentFill);
        canvas.drawCircle(const Offset(.50, .33), .014, accentFill);
      case ClothingSubtype.shirt:
        // Kerah kemeja, garis kancing & saku dada
        canvas.drawLine(
          const Offset(.41, .12),
          const Offset(.46, .23),
          detail,
        );
        canvas.drawLine(
          const Offset(.59, .12),
          const Offset(.54, .23),
          detail,
        );
        canvas.drawLine(
          const Offset(.50, .19),
          const Offset(.50, .89),
          detail,
        );
        for (final y in [.30, .44, .58, .72]) {
          canvas.drawCircle(Offset(.50, y), .013, accentFill);
        }
        canvas.drawRect(const Rect.fromLTRB(.56, .34, .66, .45), detail);
      case ClothingSubtype.hoodie:
        // Garis hood, tali, kantong kanguru, & rib bawah
        canvas.drawArc(
          const Rect.fromLTRB(.37, .12, .63, .28),
          0,
          3.14,
          false,
          detail,
        );
        canvas.drawLine(
          const Offset(.46, .24),
          const Offset(.46, .39),
          detail,
        );
        canvas.drawLine(
          const Offset(.54, .24),
          const Offset(.54, .39),
          detail,
        );
        canvas.drawPath(
          Path()
            ..moveTo(.37, .58)
            ..lineTo(.63, .58)
            ..lineTo(.66, .78)
            ..lineTo(.34, .78)
            ..close(),
          detail,
        );
        canvas.drawLine(
          const Offset(.27, .82),
          const Offset(.73, .82),
          detail,
        );
      case ClothingSubtype.sweater:
        canvas.drawArc(
          const Rect.fromLTRB(.39, .11, .61, .24),
          0.1,
          2.94,
          false,
          detail,
        );
        canvas.drawLine(
          const Offset(.27, .80),
          const Offset(.73, .80),
          detail,
        );
        canvas.drawLine(
          const Offset(.11, .72),
          const Offset(.21, .74),
          detail,
        );
        canvas.drawLine(
          const Offset(.89, .72),
          const Offset(.79, .74),
          detail,
        );
      case ClothingSubtype.tankTop:
        canvas.drawLine(
          const Offset(.27, .80),
          const Offset(.73, .80),
          detail,
        );
      case ClothingSubtype.blouse:
        canvas.drawLine(
          const Offset(.50, .27),
          const Offset(.50, .86),
          detail,
        );
      case ClothingSubtype.jeans:
        canvas.drawLine(
          const Offset(.30, .17),
          const Offset(.70, .17),
          detail,
        );
        canvas.drawLine(
          const Offset(.50, .17),
          const Offset(.50, .34),
          detail,
        );
        canvas.drawArc(
          const Rect.fromLTRB(.24, .14, .41, .30),
          0,
          1.5,
          false,
          detail,
        );
        canvas.drawArc(
          const Rect.fromLTRB(.59, .14, .76, .30),
          1.64,
          1.5,
          false,
          detail,
        );
      case ClothingSubtype.trousers:
        canvas.drawLine(
          const Offset(.31, .16),
          const Offset(.69, .16),
          detail,
        );
        canvas.drawLine(
          const Offset(.39, .24),
          const Offset(.36, .88),
          detail,
        );
        canvas.drawLine(
          const Offset(.61, .24),
          const Offset(.64, .88),
          detail,
        );
      case ClothingSubtype.shorts:
        canvas.drawLine(
          const Offset(.28, .25),
          const Offset(.72, .25),
          detail,
        );
        canvas.drawLine(
          const Offset(.50, .25),
          const Offset(.50, .41),
          detail,
        );
      case ClothingSubtype.skirt:
        canvas.drawLine(
          const Offset(.32, .21),
          const Offset(.68, .21),
          detail,
        );
        canvas.drawLine(
          const Offset(.43, .21),
          const Offset(.37, .82),
          detail,
        );
        canvas.drawLine(
          const Offset(.57, .21),
          const Offset(.63, .82),
          detail,
        );
      case ClothingSubtype.jacket:
        canvas.drawLine(
          const Offset(.50, .18),
          const Offset(.50, .87),
          detail,
        );
        canvas.drawLine(
          const Offset(.27, .81),
          const Offset(.73, .81),
          detail,
        );
        canvas.drawLine(
          const Offset(.34, .56),
          const Offset(.38, .68),
          detail,
        );
        canvas.drawLine(
          const Offset(.66, .56),
          const Offset(.62, .68),
          detail,
        );
      case ClothingSubtype.blazer:
        // Lapel & kancing blazer
        canvas.drawLine(
          const Offset(.42, .10),
          const Offset(.38, .34),
          detail,
        );
        canvas.drawLine(
          const Offset(.58, .10),
          const Offset(.62, .34),
          detail,
        );
        canvas.drawLine(
          const Offset(.50, .38),
          const Offset(.50, .89),
          detail,
        );
        canvas.drawCircle(const Offset(.50, .50), .016, accentFill);
        canvas.drawCircle(const Offset(.50, .64), .016, accentFill);
        canvas.drawRect(const Rect.fromLTRB(.56, .62, .68, .69), detail);
      case ClothingSubtype.cardigan:
        canvas.drawLine(
          const Offset(.50, .34),
          const Offset(.50, .89),
          detail,
        );
        for (final y in [.44, .58, .72]) {
          canvas.drawCircle(Offset(.50, y), .015, accentFill);
        }
        canvas.drawRect(const Rect.fromLTRB(.32, .66, .43, .77), detail);
        canvas.drawRect(const Rect.fromLTRB(.57, .66, .68, .77), detail);
      case ClothingSubtype.coat:
        canvas.drawLine(
          const Offset(.42, .08),
          const Offset(.37, .32),
          detail,
        );
        canvas.drawLine(
          const Offset(.58, .08),
          const Offset(.63, .32),
          detail,
        );
        canvas.drawLine(
          const Offset(.50, .28),
          const Offset(.50, .93),
          detail,
        );
        canvas.drawLine(
          const Offset(.26, .52),
          const Offset(.74, .52),
          detail,
        );
      case ClothingSubtype.sneakers:
        // Sol putih & tali sepatu
        canvas.drawRect(
          const Rect.fromLTRB(.10, .70, .92, .78),
          Paint()..color = soleColor,
        );
        canvas.drawRect(const Rect.fromLTRB(.10, .70, .92, .78), outline);
        for (final i in [0, 1, 2]) {
          final x = .42 + i * .07;
          final y = .49 + i * .03;
          canvas.drawLine(Offset(x, y), Offset(x + .05, y - .04), detail);
        }
      case ClothingSubtype.loafers:
        // Sol tipis + hak + strap penny loafer
        canvas.drawRect(
          const Rect.fromLTRB(.12, .72, .92, .77),
          Paint()..color = Color.lerp(color, Colors.black, .45)!,
        );
        canvas.drawRect(
          const Rect.fromLTRB(.12, .77, .34, .81),
          Paint()..color = Color.lerp(color, Colors.black, .55)!,
        );
        canvas.drawLine(
          const Offset(.48, .58),
          const Offset(.56, .68),
          detail,
        );
      case ClothingSubtype.boots:
        // Sol tebal & tali boot
        canvas.drawRect(
          const Rect.fromLTRB(.16, .74, .90, .82),
          Paint()..color = Color.lerp(color, Colors.black, .45)!,
        );
        canvas.drawRect(const Rect.fromLTRB(.16, .74, .90, .82), outline);
        for (final y in [.30, .38, .46]) {
          canvas.drawLine(Offset(.36, y), Offset(.43, y), detail);
        }
      case ClothingSubtype.sandals:
        // Strap depan & pergelangan
        final strap = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = .055
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(.58, .64), const Offset(.74, .50), strap);
        canvas.drawLine(const Offset(.58, .64), const Offset(.74, .50), detail);
        canvas.drawLine(const Offset(.20, .64), const Offset(.22, .48), strap);
        canvas.drawLine(const Offset(.20, .64), const Offset(.22, .48), detail);
      case ClothingSubtype.cap:
        // Kancing atas & jahitan panel
        canvas.drawCircle(const Offset(.50, .25), .02, accentFill);
        canvas.drawLine(
          const Offset(.50, .26),
          const Offset(.62, .62),
          detail,
        );
        canvas.drawLine(
          const Offset(.15, .64),
          const Offset(.80, .60),
          detail,
        );
      case ClothingSubtype.beanie:
        // Lipatan rib bawah & garis rajut
        canvas.drawRect(
          const Rect.fromLTRB(.19, .58, .81, .72),
          Paint()..color = color,
        );
        canvas.drawRect(const Rect.fromLTRB(.19, .58, .81, .72), outline);
        for (final x in [.30, .40, .50, .60, .70]) {
          canvas.drawLine(Offset(x, .58), Offset(x, .72), detail);
        }
      case ClothingSubtype.bucketHat:
        canvas.drawLine(
          const Offset(.24, .56),
          const Offset(.76, .56),
          detail,
        );
      case ClothingSubtype.bag:
        // Tali pegangan & tutup tas
        canvas.drawArc(
          const Rect.fromLTRB(.34, .20, .66, .58),
          3.14159,
          3.14159,
          false,
          outline,
        );
        canvas.drawLine(const Offset(.20, .54), const Offset(.80, .54), detail);
        canvas.drawCircle(const Offset(.50, .58), .025, accentFill);
      case ClothingSubtype.watch:
        // Kaca jam & jarum
        canvas.drawCircle(const Offset(.50, .50), .14, detail);
        canvas.drawLine(const Offset(.50, .50), const Offset(.50, .40), outline);
        canvas.drawLine(const Offset(.50, .50), const Offset(.57, .53), outline);
      case ClothingSubtype.belt:
        // Gesper & lubang ikat pinggang
        canvas.drawRect(const Rect.fromLTRB(.62, .40, .76, .61), outline);
        canvas.drawLine(const Offset(.66, .505), const Offset(.80, .505), outline);
        for (final x in [.84, .89]) {
          canvas.drawCircle(Offset(x, .505), .012, accentFill);
        }
      case ClothingSubtype.glasses:
        // Gagang kacamata
        canvas.drawLine(const Offset(.08, .46), const Offset(.02, .42), outline);
        canvas.drawLine(const Offset(.92, .46), const Offset(.98, .42), outline);
      case ClothingSubtype.jewelry:
        // Kilau permata
        canvas.drawCircle(const Offset(.50, .78), .03, accentFill);
    }
  }

  @override
  bool shouldRepaint(_ClothingPainter old) =>
      old.category != category ||
      old.subtype != subtype ||
      old.pattern != pattern ||
      old.color != color;
}
