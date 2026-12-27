import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'config.dart';
import 'money.dart';
import 'orders.dart';

String statusLabel(OrderStatus status) => switch (status) {
  OrderStatus.placed => 'Waiting for the kitchen',
  OrderStatus.accepted => 'Accepted',
  OrderStatus.preparing => 'Being cooked',
  OrderStatus.ready => 'Ready',
  OrderStatus.outForDelivery => 'On the way',
  OrderStatus.delivered => 'Delivered',
  OrderStatus.rejected => 'Not accepted',
  OrderStatus.cancelled => 'Cancelled',
};

class OrdersPage extends ConsumerWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!Config.isConnected) {
      return const Center(
        child: Padding(padding: EdgeInsets.all(32), child: Text('Orders appear once a kitchen is connected.')),
      );
    }
    final orders = ref.watch(ordersProvider);
    return orders.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Center(
        child: Padding(padding: EdgeInsets.all(32), child: Text('Could not load your orders.')),
      ),
      data: (list) {
        if (list.isEmpty) {
          return const Center(
            child: Padding(padding: EdgeInsets.all(32), child: Text('No orders yet. Your orders will show here.')),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (context, i) => _OrderTile(list[i]),
        );
      },
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile(this.order);

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final over = order.status.isOver;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Text('#${order.code}  ·  ₹${rupees(order.totalPaise)}'),
        subtitle: Text('${order.isDelivery ? 'Delivery' : 'Pickup'} · ${statusLabel(order.status)}'),
        leading: CircleAvatar(
          backgroundColor: over ? colors.surfaceContainerHighest : colors.primaryContainer,
          child: Icon(over ? Icons.history : Icons.local_dining),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderDetailPage(order.id))),
      ),
    );
  }
}

class OrderDetailPage extends ConsumerWidget {
  const OrderDetailPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch the live list so the status updates here too.
    final order = ref.watch(ordersProvider).value?.where((o) => o.id == orderId).firstOrNull;
    final lines = ref.watch(orderLinesProvider(orderId));
    final theme = Theme.of(context);

    if (order == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('Order #${order.code}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Steps(order),
          const SizedBox(height: 16),
          if (order.paymentMethod == 'upi' && !order.isPaid && order.status != OrderStatus.rejected)
            Card(
              color: theme.colorScheme.primaryContainer,
              child: const ListTile(
                leading: Icon(Icons.qr_code),
                title: Text('Pay by UPI'),
                subtitle: Text('Pay the kitchen by UPI. They will mark it received.'),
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
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${line.quantity} × ${line.name}'),
                    trailing: Text('₹${rupees(line.linePaise)}'),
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
            const SizedBox(height: 8),
            Text('Delivering to', style: theme.textTheme.titleMedium),
            Text(order.address!),
          ],
          const SizedBox(height: 24),
          if (order.status == OrderStatus.placed)
            OutlinedButton(onPressed: () => _cancel(context, ref), child: const Text('Cancel order')),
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

/// The steps for this order, with the reached ones filled in.
class _Steps extends StatelessWidget {
  const _Steps(this.order);

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (order.status == OrderStatus.rejected || order.status == OrderStatus.cancelled) {
      return Card(
        color: colors.surfaceContainerHighest,
        child: ListTile(leading: const Icon(Icons.cancel_outlined), title: Text(statusLabel(order.status))),
      );
    }
    final steps = <(OrderStatus, String)>[
      (OrderStatus.placed, 'Placed'),
      (OrderStatus.accepted, 'Accepted'),
      (OrderStatus.preparing, 'Cooking'),
      (OrderStatus.ready, order.isDelivery ? 'Ready' : 'Ready for pickup'),
      if (order.isDelivery) (OrderStatus.outForDelivery, 'On the way'),
      (OrderStatus.delivered, order.isDelivery ? 'Delivered' : 'Collected'),
    ];
    final reachedIndex = steps.lastIndexWhere((s) => s.$1.index <= order.status.index);
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              i <= reachedIndex ? Icons.check_circle : Icons.radio_button_unchecked,
              color: i <= reachedIndex ? colors.primary : colors.outlineVariant,
            ),
            title: Text(
              steps[i].$2,
              style: TextStyle(fontWeight: i == reachedIndex ? FontWeight.w700 : FontWeight.w400),
            ),
          ),
      ],
    );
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
