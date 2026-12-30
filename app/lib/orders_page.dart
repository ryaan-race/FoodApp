import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'cart.dart';
import 'food_art.dart';
import 'kitchen.dart';
import 'menu.dart';
import 'money.dart';
import 'nav.dart';
import 'orders.dart';
import 'theme.dart';
import 'widgets.dart';

String statusLabel(OrderStatus status) => switch (status) {
  OrderStatus.placed => 'Waiting',
  OrderStatus.accepted => 'Accepted',
  OrderStatus.preparing => 'On the stove',
  OrderStatus.ready => 'Packed',
  OrderStatus.outForDelivery => 'On the way',
  OrderStatus.delivered => 'Delivered',
  OrderStatus.rejected => 'Not accepted',
  OrderStatus.cancelled => 'Cancelled',
};

class OrdersPage extends ConsumerWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return ref
        .watch(ordersProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => const EmptyNote('Could not load your orders.', icon: Icons.receipt_long_outlined),
          data: (list) {
            if (list.isEmpty) {
              return const EmptyNote('No orders yet. Your orders will show here.', icon: Icons.receipt_long_outlined);
            }
            final active = list.where((o) => !o.status.isOver).toList();
            final past = list.where((o) => o.status.isOver).toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              children: [
                Text('Your orders', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 14),
                for (final o in active) ...[OrderTracker(o), const SizedBox(height: 28)],
                if (past.isNotEmpty) ...[
                  Text('Earlier', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 10),
                  for (final o in past) _PastTile(o),
                ],
              ],
            );
          },
        );
  }
}

void _openOrder(BuildContext context, CustomerOrder order) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderDetailPage(order.id)));

/// One order in progress: the burner, how long is left, and the steps.
class OrderTracker extends ConsumerWidget {
  const OrderTracker(this.order, {super.key, this.inDetail = false});

  final CustomerOrder order;

  /// On the order's own page the dishes and total are already shown.
  final bool inDetail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final phone = ref.watch(kitchenProvider).value?.kitchen?.phone;
    final lines = ref.watch(orderLinesProvider(order.id)).value ?? const [];
    final first = lines.firstOrNull;
    final cooking = order.status == OrderStatus.accepted || order.status == OrderStatus.preparing;
    final quiet = TextStyle(color: colors.onSurfaceVariant, fontSize: 16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!inDetail)
          Row(
            children: [
              Expanded(child: Text('Order #${order.code}', style: quiet)),
              Text('₹${rupees(order.totalPaise)}', style: quiet),
            ],
          ),
        const SizedBox(height: 10),
        Center(
          child: SizedBox.square(
            dimension: 220,
            child: CustomPaint(
              painter: _Burner(
                grate: colors.surfaceContainerHighest,
                flame: cooking ? const Color(0xFF4B9DF0) : Colors.transparent,
              ),
              child: Center(
                // The menu knows which dishes are vegetarian; the order does not.
                child: Image.asset(foodArt(first?.name ?? 'biryani', isVeg: _isVeg(ref, first?.name)), width: 150),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _Headline(order),
        const SizedBox(height: 20),
        _Steps(order),
        if (!inDetail) ...[
          const SizedBox(height: 14),
          Text([for (final l in lines) '${l.quantity} × ${l.name}'].join(', '), style: quiet),
          const SizedBox(height: 14),
          OutlinedButton(onPressed: () => _openOrder(context, order), child: const Text('See the order')),
        ],
        if (phone != null && phone.isNotEmpty) ...[const SizedBox(height: 10), CallKitchen(phone)],
      ],
    );
  }

  bool _isVeg(WidgetRef ref, String? name) =>
      ref.watch(menuProvider).value?.menu?.dishes.where((d) => d.name == name).firstOrNull?.isVeg ?? true;
}

/// Counts down to the promised time while the page is open.
class _Headline extends StatefulWidget {
  const _Headline(this.order);

  final CustomerOrder order;

  @override
  State<_Headline> createState() => _HeadlineState();
}

class _HeadlineState extends State<_Headline> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 20), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (title, text) = headline(widget.order, DateTime.now());
    return Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontFamily: Brand.condensed, fontWeight: FontWeight.w800, fontSize: 33, height: 1.1),
        ),
        if (text.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 16),
          ),
        ],
      ],
    );
  }
}

/// A gas burner seen from above: the grate, and flames while the food cooks.
class _Burner extends CustomPainter {
  const _Burner({required this.grate, required this.flame});

  final Color grate;
  final Color flame;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final bar = Paint()
      ..color = grate
      ..strokeWidth = r * 0.08
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(c, r * 0.8, bar);
    for (var i = 0; i < 4; i++) {
      final a = i * pi / 2;
      canvas.drawLine(c + Offset.fromDirection(a, r * 0.66), c + Offset.fromDirection(a, r * 0.95), bar);
    }
    for (var i = 0; i < 24; i++) {
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(i * pi / 12)
        ..translate(r * 0.84, 0);
      final long = i.isEven ? r * 0.14 : r * 0.1;
      final path = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(long * 0.4, r * 0.05, long, 0)
        ..quadraticBezierTo(long * 0.4, -r * 0.05, 0, 0);
      canvas
        ..drawPath(path, Paint()..color = flame.a == 0 ? flame : flame.withValues(alpha: i.isEven ? 1 : 0.7))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Burner old) => old.grate != grate || old.flame != flame;
}

class _Steps extends StatelessWidget {
  const _Steps(this.order);

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final steps = [
      (OrderStatus.placed, 'Order received'),
      (OrderStatus.accepted, 'Accepted'),
      (OrderStatus.preparing, 'On the stove'),
      (OrderStatus.ready, order.isDelivery ? 'Packed' : 'Ready to pick up'),
      if (order.isDelivery) (OrderStatus.outForDelivery, 'On the way'),
      (OrderStatus.delivered, order.isDelivery ? 'Delivered' : 'Picked up'),
    ];
    final reached = steps.lastIndexWhere((s) => s.$1.index <= order.status.index);
    return Column(
      children: [
        for (final (i, step) in steps.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < reached
                            ? colors.secondary
                            : i == reached
                            ? Brand.accent
                            : colors.surfaceContainerHighest,
                      ),
                      child: i > reached
                          ? null
                          : Icon(
                              i < reached || step.$1 == OrderStatus.delivered ? Icons.check : Icons.soup_kitchen,
                              size: 18,
                              color: i < reached ? colors.onSecondary : Brand.onAccent,
                            ),
                    ),
                    if (i < steps.length - 1)
                      Expanded(
                        child: Container(
                          width: 3,
                          constraints: const BoxConstraints(minHeight: 16),
                          color: i < reached ? colors.secondary : colors.surfaceContainerHighest,
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 18),
                    child: Text(
                      step.$2,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: i <= reached ? colors.onSurface : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PastTile extends ConsumerWidget {
  const _PastTile(this.order);

  final CustomerOrder order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final delivered = order.status == OrderStatus.delivered;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openOrder(context, order),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('#${order.code}, ₹${rupees(order.totalPaise)}', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 3),
                    Text.rich(
                      TextSpan(
                        text: '${_date(order.createdAt.toLocal())}, ',
                        children: [
                          TextSpan(
                            text: statusLabel(order.status),
                            style: TextStyle(color: delivered ? colors.secondary : colors.error),
                          ),
                        ],
                      ),
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (delivered)
                TextButton(
                  onPressed: () => _reorder(context, ref),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Order again', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _reorder(BuildContext context, WidgetRef ref) async {
    final menu = ref.read(menuProvider).value?.menu;
    final messenger = ScaffoldMessenger.of(context);
    if (menu == null) return;
    final lines = await ref.read(orderLinesProvider(order.id).future);
    final byName = {for (final d in menu.dishes) d.name.toLowerCase(): d};
    var added = 0;
    var missing = 0;
    for (final line in lines) {
      final dish = byName[line.name.toLowerCase()];
      if (dish != null && !dish.isSoldOut) {
        ref.read(cartProvider.notifier).setQuantity(dish, line.quantity);
        added++;
      } else {
        missing++;
      }
    }
    if (added > 0) ref.read(tabProvider.notifier).go(Tabs.cart);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          added == 0
              ? 'Those dishes are not on the menu right now.'
              : missing == 0
              ? 'Added to your cart.'
              : 'Added $added to your cart. $missing not available now.',
        ),
      ),
    );
  }

  String _date(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${months[d.month - 1]}';
  }
}

class OrderDetailPage extends ConsumerWidget {
  const OrderDetailPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(ordersProvider).value?.where((o) => o.id == orderId).firstOrNull;
    if (order == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final lines = ref.watch(orderLinesProvider(orderId));
    final refused = order.status == OrderStatus.rejected || order.status == OrderStatus.cancelled;
    final upiId = ref.watch(kitchenProvider).value?.kitchen?.upiId;
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(title: Text('Order #${order.code}')),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            if (refused) Notice(headline(order, DateTime.now()).$1) else OrderTracker(order, inDetail: true),
            gap,
            if (order.paymentMethod == 'upi' && !order.isPaid && !refused) ...[
              Notice(
                upiId == null
                    ? 'Pay the kitchen by UPI. They mark it paid when it arrives.'
                    : 'Pay ₹${rupees(order.totalPaise)} by UPI to $upiId. The kitchen marks it paid when it arrives.',
              ),
              gap,
            ],
            PaperSlip(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  lines.when(
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (_, _) => const Text('Could not load the dishes.'),
                    data: (items) => Column(
                      children: [
                        for (final line in items)
                          SlipRow('${line.quantity} × ${line.name}', '₹${rupees(line.linePaise)}'),
                      ],
                    ),
                  ),
                  const DashedLine(),
                  if (order.isDelivery)
                    SlipRow('Delivery', order.deliveryFeePaise == 0 ? 'Free' : '₹${rupees(order.deliveryFeePaise)}'),
                  SlipRow('Total', '₹${rupees(order.totalPaise)}', strong: true),
                  SlipRow(order.paymentMethod == 'cash' ? 'Cash' : 'UPI', order.isPaid ? 'Paid' : 'Not paid yet'),
                  if (order.address != null) ...[
                    const SizedBox(height: 10),
                    Text('Deliver to: ${order.address}', style: const TextStyle(fontSize: 16)),
                  ],
                ],
              ),
            ),
            if (order.status == OrderStatus.placed) ...[
              gap,
              OutlinedButton(
                onPressed: () => _cancel(context, ref),
                style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                child: const Text('Cancel order'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel this order?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('No')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Yes, cancel')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await ref.read(orderServiceProvider).cancel(orderId);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Could not cancel. The kitchen may have started it.')));
      }
    }
  }
}
