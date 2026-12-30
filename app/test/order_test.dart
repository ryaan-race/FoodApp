import 'package:flutter_test/flutter_test.dart';
import 'package:orders/money.dart';
import 'package:orders/orders.dart';

void main() {
  test('rupees formats whole and part amounts', () {
    expect(rupees(12000), '120');
    expect(rupees(9950), '99.50');
    expect(rupees(5), '0.05');
  });

  test('order status maps from the database name', () {
    expect(OrderStatus.fromName('out_for_delivery'), OrderStatus.outForDelivery);
    expect(OrderStatus.fromName('placed'), OrderStatus.placed);
    expect(OrderStatus.delivered.isOver, isTrue);
    expect(OrderStatus.preparing.isOver, isFalse);
  });

  test('an order row becomes a CustomerOrder', () {
    final order = CustomerOrder.fromRow({
      'id': 'o1',
      'code': '1227-0042',
      'status': 'accepted',
      'fulfilment': 'delivery',
      'payment_method': 'upi',
      'payment_status': 'pending',
      'address': '12 MG Road',
      'items_total_paise': 24000,
      'delivery_fee_paise': 3000,
      'total_paise': 27000,
      'created_at': '2026-12-27T19:00:00Z',
    });
    expect(order.code, '1227-0042');
    expect(order.status, OrderStatus.accepted);
    expect(order.isDelivery, isTrue);
    expect(order.isPaid, isFalse);
    expect(order.totalPaise, 27000);
  });

  test('the headline counts down to the promised time', () {
    final now = DateTime.utc(2026, 12, 30, 12);
    CustomerOrder at(String status, {String? readyBy}) => CustomerOrder.fromRow({
      'id': 'o',
      'code': '1',
      'status': status,
      'fulfilment': 'pickup',
      'payment_method': 'cash',
      'payment_status': 'pending',
      'address': null,
      'items_total_paise': 0,
      'delivery_fee_paise': 0,
      'total_paise': 0,
      'created_at': '2026-12-30T11:30:00Z',
      'ready_by': readyBy,
    });
    expect(headline(at('preparing', readyBy: '2026-12-30T12:17:30Z'), now).$1, 'Ready in about 18 min');
    expect(headline(at('preparing', readyBy: '2026-12-30T11:59:00Z'), now).$1, 'Almost ready');
    expect(headline(at('preparing'), now).$1, 'In the kitchen');
    expect(headline(at('ready'), now).$1, 'Ready to pick up');
  });
}
