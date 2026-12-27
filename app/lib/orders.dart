import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cart.dart';
import 'config.dart';

/// The steps an order moves through, in order, for the delivery and pickup paths.
enum OrderStatus {
  placed,
  accepted,
  preparing,
  ready,
  outForDelivery,
  delivered,
  rejected,
  cancelled;

  static OrderStatus fromName(String value) => switch (value) {
    'placed' => placed,
    'accepted' => accepted,
    'preparing' => preparing,
    'ready' => ready,
    'out_for_delivery' => outForDelivery,
    'delivered' => delivered,
    'rejected' => rejected,
    _ => cancelled,
  };

  bool get isOver => this == delivered || this == rejected || this == cancelled;
}

@immutable
class CustomerOrder {
  const CustomerOrder({
    required this.id,
    required this.code,
    required this.status,
    required this.isDelivery,
    required this.paymentMethod,
    required this.isPaid,
    required this.address,
    required this.itemsPaise,
    required this.deliveryFeePaise,
    required this.totalPaise,
    required this.createdAt,
  });

  factory CustomerOrder.fromRow(Map<String, dynamic> row) => CustomerOrder(
    id: row['id'] as String,
    code: row['code'] as String,
    status: OrderStatus.fromName(row['status'] as String),
    isDelivery: row['fulfilment'] == 'delivery',
    paymentMethod: row['payment_method'] as String,
    isPaid: row['payment_status'] == 'paid',
    address: row['address'] as String?,
    itemsPaise: (row['items_total_paise'] as num).toInt(),
    deliveryFeePaise: (row['delivery_fee_paise'] as num).toInt(),
    totalPaise: (row['total_paise'] as num).toInt(),
    createdAt: DateTime.parse(row['created_at'] as String),
  );

  final String id;
  final String code;
  final OrderStatus status;
  final bool isDelivery;
  final String paymentMethod;
  final bool isPaid;
  final String? address;
  final int itemsPaise;
  final int deliveryFeePaise;
  final int totalPaise;
  final DateTime createdAt;
}

/// The customer's own orders, newest first, kept live.
final ordersProvider = StreamProvider<List<CustomerOrder>>((ref) {
  if (!Config.isConnected) return Stream.value(const []);
  return Supabase.instance.client
      .from('orders')
      .stream(primaryKey: ['id'])
      .order('created_at')
      .map((rows) => [for (final r in rows) CustomerOrder.fromRow(r)]);
});

@immutable
class OrderLine {
  const OrderLine({required this.name, required this.quantity, required this.linePaise});
  final String name;
  final int quantity;
  final int linePaise;
}

/// The lines of one order, fetched once for its detail view.
final orderLinesProvider = FutureProvider.family<List<OrderLine>, String>((ref, orderId) async {
  final rows = await Supabase.instance.client
      .from('order_items')
      .select('name, quantity, line_total_paise')
      .eq('order_id', orderId);
  return [
    for (final r in rows)
      OrderLine(
        name: r['name'] as String,
        quantity: (r['quantity'] as num).toInt(),
        linePaise: (r['line_total_paise'] as num).toInt(),
      ),
  ];
});

final orderServiceProvider = Provider((ref) => OrderService(ref));

class OrderPlaced {
  const OrderPlaced(this.code);
  final String code;
}

class OrderService {
  OrderService(this.ref);

  final Ref ref;

  /// Places the cart as an order. Returns the new order's code, or throws a
  /// [PostgrestException] whose message explains why the kitchen refused it.
  Future<OrderPlaced> place({
    required Cart cart,
    required bool delivery,
    required String paymentMethod,
    required String name,
    required String phone,
    String? address,
    String note = '',
  }) async {
    final row = await Supabase.instance.client.rpc(
      'place_order',
      params: {
        'items': cart.toItems(),
        'fulfilment': delivery ? 'delivery' : 'pickup',
        'payment_method': paymentMethod,
        'customer_name': name,
        'customer_phone': phone,
        'address': address,
        'note': note,
      },
    ) as Map<String, dynamic>;
    ref.read(cartProvider.notifier).clear();
    return OrderPlaced(row['code'] as String);
  }

  Future<void> cancel(String orderId) async {
    await Supabase.instance.client.rpc('cancel_order', params: {'order_id': orderId});
  }
}
