import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The green/red square-with-dot mark used across the app and in menus.
class VegMark extends StatelessWidget {
  const VegMark({super.key, required this.isVeg, this.size = 16});

  final bool isVeg;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = isVeg ? Brand.veg : Brand.nonVeg;
    return Semantics(
      label: isVeg ? 'Vegetarian' : 'Non-vegetarian',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 1.6),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Center(
          child: isVeg
              ? Container(
                  width: size * 0.42,
                  height: size * 0.42,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                )
              : CustomPaint(size: Size(size * 0.5, size * 0.42), painter: _Triangle(color)),
        ),
      ),
    );
  }
}

class _Triangle extends CustomPainter {
  _Triangle(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Triangle old) => old.color != color;
}

/// A small rounded label, e.g. "Bestseller", "Sold out".
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.color, this.filled = false});

  final String text;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: filled ? null : Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: filled ? Colors.white : color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// Deterministic warm gradient for a dish, so photoless dishes still look
/// intentional. Keyed off the dish id/name so the same dish is always the same.
LinearGradient foodGradient(String key) {
  const palettes = [
    [Color(0xFFFFE4C4), Color(0xFFFFC98A)],
    [Color(0xFFFFD9D1), Color(0xFFFFB3A0)],
    [Color(0xFFE6F0C9), Color(0xFFC6E08E)],
    [Color(0xFFE3D7FF), Color(0xFFC4AEF5)],
    [Color(0xFFFFF0C2), Color(0xFFFFD95E)],
    [Color(0xFFD1ECFF), Color(0xFF9FD4F5)],
  ];
  final i = key.codeUnits.fold(0, (a, b) => a + b) % palettes.length;
  return LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: palettes[i]);
}

/// A dish photo with a graceful gradient placeholder when there is none.
class DishThumb extends StatelessWidget {
  const DishThumb({
    super.key,
    required this.url,
    required this.gradientKey,
    this.size = 104,
    this.width,
    this.height,
    this.radius = 16,
  });

  final String? url;
  final String gradientKey;
  final double size;
  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final w = width ?? size;
    final h = height ?? size;
    final placeholder = Container(
      width: w,
      height: h,
      decoration: BoxDecoration(gradient: foodGradient(gradientKey)),
      child: Icon(Icons.restaurant, color: Colors.white.withValues(alpha: 0.8), size: (w < h ? w : h) * 0.34),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null
          ? placeholder
          : CachedNetworkImage(
              imageUrl: url!,
              width: w,
              height: h,
              fit: BoxFit.cover,
              placeholder: (_, _) => placeholder,
              errorWidget: (_, _, _) => placeholder,
            ),
    );
  }
}

/// A section heading with the little orange underline used on the home feed.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.padding = const EdgeInsets.fromLTRB(16, 20, 16, 8)});

  final String title;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Container(
            height: 3,
            width: 34,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Brand.orange, Colors.transparent]),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}
