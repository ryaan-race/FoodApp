import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/account.dart';
import 'package:orders/cart.dart';
import 'package:orders/kitchen.dart';
import 'package:orders/menu.dart';
import 'package:orders/order_pages.dart';
import 'package:orders/orders.dart';
import 'package:shared_preferences/shared_preferences.dart';

Dish dish(String id, int price) => Dish.fromRow({
  'id': id,
  'category_id': 'c',
  'name': 'Dish $id',
  'description': '',
  'price_paise': price,
  'is_veg': true,
  'is_special': false,
  'is_sold_out': false,
  'photo_path': null,
  'sort_order': 1,
});

const kitchen = Kitchen(
  name: 'Asha',
  tagline: '',
  isOpen: true,
  closedMessage: '',
  minOrderPaise: 10000,
  deliveryFeePaise: 3000,
  freeDeliveryAbovePaise: 50000,
  upiId: 'asha@okbank',
);

class FakeOrders extends OrderService {
  FakeOrders(super.ref, {this.fail});
  final String? fail;
  PlaceCall? lastCall;

  @override
  Future<OrderPlaced> place({
    required Cart cart,
    required bool delivery,
    required String paymentMethod,
    required String name,
    required String phone,
    String? address,
    String note = '',
  }) async {
    if (fail != null) throw Exception(fail);
    lastCall = PlaceCall(delivery: delivery, payment: paymentMethod, name: name, phone: phone, address: address);
    ref.read(cartProvider.notifier).clear();
    return const OrderPlaced('1227-0001');
  }
}

class PlaceCall {
  PlaceCall({required this.delivery, required this.payment, required this.name, required this.phone, this.address});
  final bool delivery;
  final String payment;
  final String name;
  final String phone;
  final String? address;
}

Widget wrap(ProviderContainer container) => UncontrolledProviderScope(
  container: container,
  child: const MaterialApp(home: CheckoutPage()),
);

ProviderContainer containerWith({String? fail}) {
  final c = ProviderContainer(
    overrides: [
      kitchenProvider.overrideWith((ref) => Stream.value(const KitchenState(kitchen))),
      customerProvider.overrideWith((ref) => Stream.value(const Customer(name: 'Asha', email: 'a@b.c'))),
      orderServiceProvider.overrideWith((ref) => FakeOrders(ref, fail: fail)),
    ],
  );
  addTearDown(c.dispose);
  c.read(cartProvider.notifier).add(dish('a', 24000));
  return c;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a missing address blocks a delivery order', (tester) async {
    final c = containerWith();
    await tester.pumpWidget(wrap(c));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone number'), '9876543210');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text('Please enter the address'), findsOneWidget);
    expect((c.read(orderServiceProvider) as FakeOrders).lastCall, isNull);
  });

  testWidgets('a complete delivery order is sent and the cart is cleared', (tester) async {
    final c = containerWith();
    await tester.pumpWidget(wrap(c));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone number'), '98765 43210');
    await tester.enterText(find.widgetWithText(TextFormField, 'Delivery address'), '12 MG Road');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    final call = (c.read(orderServiceProvider) as FakeOrders).lastCall!;
    expect(call.delivery, isTrue);
    expect(call.phone, '98765 43210');
    expect(call.address, '12 MG Road');
    expect(c.read(cartProvider).isEmpty, isTrue);
  });

  testWidgets('the total adds the delivery fee below the free threshold', (tester) async {
    final c = containerWith();
    await tester.pumpWidget(wrap(c));
    await tester.pumpAndSettle();
    // Items 240 + delivery 30 = 270.
    expect(find.text('Place order · ₹270'), findsOneWidget);
  });

  testWidgets('when the kitchen refuses, its message is shown', (tester) async {
    final c = containerWith(fail: 'The kitchen is closed right now.');
    await tester.pumpWidget(wrap(c));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone number'), '9876543210');
    await tester.enterText(find.widgetWithText(TextFormField, 'Delivery address'), '12 MG Road');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('kitchen is closed'), findsOneWidget);
  });
}
