import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'cart.dart';
import 'config.dart';
import 'menu.dart';
import 'money.dart';
import 'nav.dart';
import 'orders.dart';
import 'theme.dart';

String statusLabel(OrderStatus status) => switch (status) {
  OrderStatus.placed => 'Waiting for the kitchen',
  OrderStatus.accepted => 'Accepted',
  OrderStatus.preparing => 'Preparing your food',
  OrderStatus.ready => 'Ready',
  OrderStatus.outForDelivery => 'Out for delivery',
  OrderStatus.delivered => 'Delivered',
  OrderStatus.rejected => 'Not accepted',
  OrderStatus.cancelled => 'Cancelled',
};

String statusEmoji(OrderStatus status) => switch (status) {
  OrderStatus.placed => '🧾',
  OrderStatus.accepted => '✅',
  OrderStatus.preparing => '🍳',
  OrderStatus.ready => '🍱',
  OrderStatus.outForDelivery => '🛵',
  OrderStatus.delivered => '🎉',
  _ => '•',
};

class OrdersPage extends ConsumerWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Text('Your Orders', style: theme.textTheme.headlineMedium),
    );

    if (!Config.isConnected) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const Expanded(child: _Empty('Orders appear once a kitchen is connected.')),
        ],
      );
    }
    final orders = ref.watch(ordersProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        Expanded(
          child: orders.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const _Empty('Could not load your orders.'),
            data: (list) {
              if (list.isEmpty) return const _Empty('No orders yet.\nYour orders will show here.');
              final active = list.where((o) => !o.status.isOver).toList();
              final past = list.where((o) => o.status.isOver).toList();
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  for (final o in active) _TrackingCard(o),
                  if (past.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 12, 0, 10),
                      child: Text('Earlier orders', style: theme.textTheme.titleMedium),
                    ),
                    for (final o in past) _PastTile(o),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TrackingCard extends StatelessWidget {
  const _TrackingCard(this.order);

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final steps = _stepsFor(order);
    final reached = steps.lastIndexWhere((s) => s.$1.index <= order.status.index);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderDetailPage(order.id))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(gradient: LinearGradient(colors: [Brand.green, Brand.greenDark])),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${statusLabel(order.status)} ${statusEmoji(order.status)}',
                    style: theme.textTheme.titleLarge?.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Order #${order.code} · ₹${rupees(order.totalPaise)}',
                    style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Column(
                children: [
                  for (var i = 0; i < steps.length; i++)
                    _StepRow(label: steps[i].$2, done: i < reached, current: i == reached, last: i == steps.length - 1),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.label, required this.done, required this.current, required this.last});

  final String label;
  final bool done;
  final bool current;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final active = done || current;
    final markColor = done ? Brand.green : (current ? Brand.orange : colors.surfaceContainerHighest);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: markColor,
                  shape: BoxShape.circle,
                  boxShadow: current
                      ? [BoxShadow(color: Brand.orange.withValues(alpha: 0.25), blurRadius: 0, spreadRadius: 4)]
                      : null,
                ),
                child: Icon(
                  done ? Icons.check : (current ? Icons.circle : Icons.circle_outlined),
                  size: done ? 13 : 8,
                  color: active ? Colors.white : colors.outline,
                ),
              ),
              if (!last)
                Expanded(child: Container(width: 2, color: done ? Brand.green : colors.surfaceContainerHighest)),
            ],
          ),
          const SizedBox(width: 12),
          Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 16, top: 1),
            child: Text(
              label,
              style: TextStyle(
                fontWeight: current ? FontWeight.w800 : FontWeight.w500,
                color: active ? colors.onSurface : colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

List<(OrderStatus, String)> _stepsFor(CustomerOrder order) => [
  (OrderStatus.placed, 'Order placed'),
  (OrderStatus.accepted, 'Accepted'),
  (OrderStatus.preparing, 'Being prepared'),
  (OrderStatus.ready, order.isDelivery ? 'Ready' : 'Ready for pickup'),
  if (order.isDelivery) (OrderStatus.outForDelivery, 'Out for delivery'),
  (OrderStatus.delivered, order.isDelivery ? 'Delivered' : 'Collected'),
];

class _PastTile extends ConsumerWidget {
  const _PastTile(this.order);

  final CustomerOrder order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cancelledOrRejected = order.status == OrderStatus.cancelled || order.status == OrderStatus.rejected;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(Brand.radius),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderDetailPage(order.id))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: cancelledOrRejected ? theme.colorScheme.surfaceContainerHighest : Brand.greenSoft,
                child: Icon(
                  cancelledOrRejected ? Icons.history : Icons.check,
                  color: cancelledOrRejected ? theme.colorScheme.outline : Brand.greenDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('#${order.code} · ₹${rupees(order.totalPaise)}', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${_date(order.createdAt)} · ${statusLabel(order.status)}',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (!cancelledOrRejected)
                TextButton(
                  onPressed: () => _reorder(context, ref),
                  style: TextButton.styleFrom(
                    foregroundColor: Brand.orange,
                    textStyle: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  child: const Text('REORDER'),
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
              : 'Added $added item(s). $missing are unavailable now.',
        ),
      ),
    );
  }

  String _date(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[d.month - 1]} ${d.day}';
  }
}

class OrderDetailPage extends ConsumerWidget {
  const OrderDetailPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(ordersProvider).value?.where((o) => o.id == orderId).firstOrNull;
    final lines = ref.watch(orderLinesProvider(orderId));
    final theme = Theme.of(context);

    if (order == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final over = order.status == OrderStatus.rejected || order.status == OrderStatus.cancelled;

    return Scaffold(
      appBar: AppBar(title: Text('Order #${order.code}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (over)
            Card(
              color: theme.colorScheme.surfaceContainerHighest,
              child: ListTile(leading: const Icon(Icons.cancel_outlined), title: Text(statusLabel(order.status))),
            )
          else
            Card(
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Builder(
                  builder: (context) {
                    final steps = _stepsFor(order);
                    final reached = steps.lastIndexWhere((s) => s.$1.index <= order.status.index);
                    return Column(
                      children: [
                        for (var i = 0; i < steps.length; i++)
                          _StepRow(
                            label: steps[i].$2,
                            done: i < reached,
                            current: i == reached,
                            last: i == steps.length - 1,
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          const SizedBox(height: 16),
          if (order.paymentMethod == 'upi' && !order.isPaid && !over)
            Card(
              color: Brand.orangeSoft,
              child: const ListTile(
                leading: Icon(Icons.qr_code_2, color: Brand.orangeDark),
                title: Text(
                  'Pay by UPI',
                  style: TextStyle(color: Brand.orangeDark, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Pay the kitchen by UPI. They will mark it received.',
                  style: TextStyle(color: Brand.orangeDark),
                ),
              ),
            ),
          Text('Items', style: theme.textTheme.titleMedium),
          lines.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => const Text('Could not load the items.'),
            data: (items) => Column(
              children: [
                for (final line in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text('${line.quantity} × ${line.name}')),
                        Text('₹${rupees(line.linePaise)}'),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const Divider(),
          _Row('Items', '₹${rupees(order.itemsPaise)}'),
          if (order.isDelivery)
            _Row('Delivery', order.deliveryFeePaise == 0 ? 'Free' : '₹${rupees(order.deliveryFeePaise)}'),
          _Row('Total', '₹${rupees(order.totalPaise)}', strong: true),
          _Row('Payment', order.paymentMethod == 'cash' ? 'Cash' : 'UPI', badge: order.isPaid ? 'Paid' : 'Pending'),
          if (order.address != null) ...[
            const SizedBox(height: 12),
            Text('Delivering to', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(order.address!),
          ],
          const SizedBox(height: 24),
          if (order.status == OrderStatus.placed)
            OutlinedButton(
              onPressed: () => _cancel(context, ref),
              style: OutlinedButton.styleFrom(
                foregroundColor: Brand.nonVeg,
                side: const BorderSide(color: Color(0xFFF0C9C0)),
                minimumSize: const Size.fromHeight(50),
              ),
              child: const Text('Cancel order'),
            ),
        ],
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

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.strong = false, this.badge});

  final String label;
  final String value;
  final bool strong;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final style = strong ? Theme.of(context).textTheme.titleMedium : Theme.of(context).textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(label, style: style),
          const Spacer(),
          if (badge != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Chip(label: Text(badge!), visualDensity: VisualDensity.compact),
            ),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.receipt_long_outlined, size: 56, color: Theme.of(context).colorScheme.outlineVariant),
            const SizedBox(height: 14),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
