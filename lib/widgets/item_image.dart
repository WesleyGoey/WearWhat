import 'package:flutter/material.dart';

import '../data/models.dart';
import 'clothing_art.dart';

/// Tampilan gambar pakaian: menampilkan gambar 2D flat-lay hasil AI dari Storage
/// dengan `BoxFit.contain`, atau fallback ke ilustrasi vektor [ClothingArt].
class ItemImage extends StatelessWidget {
  const ItemImage({
    super.key,
    required this.item,
    required this.size,
    this.animated = false,
  });

  final ClothingItem item;
  final double size;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final fallback = ClothingArt.fromItem(item, size: size, animated: false);
    final url = item.photoUrl;

    Widget visual;
    if (url == null) {
      visual = fallback;
    } else {
      visual = SizedBox.square(
        dimension: size,
        child: Padding(
          padding: EdgeInsets.all(size * 0.04),
          child: Image.network(
            url,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => fallback,
            loadingBuilder: (_, child, progress) => progress == null
                ? child
                : const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
          ),
        ),
      );
    }

    if (animated) {
      visual = GentleFloat(child: visual);
    }
    return visual;
  }
}
