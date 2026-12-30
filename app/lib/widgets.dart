import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'food_art.dart';
import 'theme.dart';

/// The square-with-dot mark for vegetarian (green) and non-vegetarian (red).
class VegMark extends StatelessWidget {
  const VegMark({super.key, required this.isVeg, this.size = 15});

  final bool isVeg;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = isVeg ? colors.secondary : colors.error;
    return Semantics(
      label: isVeg ? 'Vegetarian' : 'Non-vegetarian',
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 1.8),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Container(
          width: size * 0.42,
          height: size * 0.42,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
    );
  }
}

/// A dish's photo, or its drawing until the kitchen adds one.
class DishImage extends StatelessWidget {
  const DishImage({super.key, required this.name, required this.isVeg, this.url, this.size = 92});

  final String name;
  final bool isVeg;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final drawing = Image.asset(
      foodArt(name, isVeg: isVeg),
      width: size,
      height: size,
      excludeFromSemantics: true,
    );
    if (url == null) return drawing;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.16),
      child: CachedNetworkImage(
        imageUrl: url!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (_, _) => drawing,
        errorWidget: (_, _, _) => drawing,
      ),
    );
  }
}

/// "Add", which becomes a minus, count and plus once the dish is in the cart.
class AddButton extends StatelessWidget {
  const AddButton({super.key, required this.name, required this.quantity, required this.onChanged});

  final String name;
  final int quantity;
  final ValueChanged<int> onChanged;

  static const _text = TextStyle(color: Brand.onAccent, fontWeight: FontWeight.w700, fontSize: 17);

  @override
  Widget build(BuildContext context) {
    Widget step(IconData icon, String label, VoidCallback? onTap) => Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: SizedBox(
          width: 34,
          height: 44,
          child: Icon(icon, size: 18, color: onTap == null ? Brand.onAccent.withValues(alpha: 0.4) : Brand.onAccent),
        ),
      ),
    );
    return Material(
      color: Brand.accent,
      borderRadius: BorderRadius.circular(11),
      child: quantity == 0
          ? Semantics(
              button: true,
              label: 'Add $name',
              excludeSemantics: true,
              child: InkWell(
                onTap: () => onChanged(1),
                borderRadius: BorderRadius.circular(11),
                child: const SizedBox(
                  width: 84,
                  height: 44,
                  child: Center(child: Text('Add', style: _text)),
                ),
              ),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                step(Icons.remove, 'One less $name', () => onChanged(quantity - 1)),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 26),
                  child: Text('$quantity', textAlign: TextAlign.center, style: _text),
                ),
                step(Icons.add, 'One more $name', quantity >= 50 ? null : () => onChanged(quantity + 1)),
              ],
            ),
    );
  }
}

/// A paper slip with a torn lower edge, like the one pinned in the kitchen.
class PaperSlip extends StatelessWidget {
  const PaperSlip({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _TornEdge(),
    child: Container(
      width: double.infinity,
      color: Brand.paper,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 26),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Brand.onPaper),
        child: child,
      ),
    ),
  );
}

class _TornEdge extends CustomClipper<Path> {
  static const _depth = 8.0;

  @override
  Path getClip(Size size) {
    final teeth = (size.width / 16).round();
    final step = size.width / teeth;
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - _depth);
    for (var i = teeth; i > 0; i--) {
      path
        ..lineTo((i - 0.5) * step, size.height)
        ..lineTo((i - 1) * step, size.height - _depth);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_TornEdge old) => false;
}

class DashedLine extends StatelessWidget {
  const DashedLine({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 12),
    child: SizedBox(
      width: double.infinity,
      height: 1.5,
      child: CustomPaint(painter: _Dashes()),
    ),
  );
}

class _Dashes extends CustomPainter {
  const _Dashes();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFC4BFA6)
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => false;
}

/// One "label ... amount" line on a slip.
class SlipRow extends StatelessWidget {
  const SlipRow(this.label, this.value, {super.key, this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong
        ? const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)
        : const TextStyle(fontSize: 16, color: Brand.onPaperMuted);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: strong ? style : style.copyWith(color: Brand.onPaper)),
        ],
      ),
    );
  }
}

/// A short note that needs to be noticed, such as a minimum order.
class Notice extends StatelessWidget {
  const Notice(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Text(
        message,
        style: TextStyle(color: colors.onPrimaryContainer, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// What a page shows when it has nothing yet.
class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key, this.icon, this.action});

  final String text;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 52, color: colors.outline), const SizedBox(height: 14)],
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 17),
            ),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// Opens the phone's dialler with the kitchen's number.
class CallKitchen extends StatelessWidget {
  const CallKitchen(this.phone, {super.key});

  final String phone;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: () async {
      final messenger = ScaffoldMessenger.of(context);
      final opened = await launchUrl(Uri(scheme: 'tel', path: phone)).catchError((_) => false);
      if (!opened) messenger.showSnackBar(SnackBar(content: Text('Call the kitchen on $phone')));
    },
    icon: const Icon(Icons.call_outlined, size: 20),
    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
    label: const Text('Call the kitchen'),
  );
}

/// Keeps lines short on a tablet; on a phone it changes nothing.
class PageWidth extends StatelessWidget {
  const PageWidth({super.key, required this.child, this.height});

  final Widget child;

  /// 1 for a bar that should only be as tall as its contents.
  final double? height;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: height,
    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: child),
  );
}
