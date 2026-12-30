import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:orders/account.dart';
import 'package:orders/kitchen.dart';
import 'package:orders/menu.dart';
import 'package:orders/orders.dart';

/// A small kitchen with a menu and orders, shared by the screen tests.
const _dishes = [
  ('Veg Thali', 0, 14000, true, true),
  ('Deluxe Thali', 0, 18000, true, false),
  ('Chicken Biryani', 1, 22000, false, true),
  ('Egg Biryani', 1, 16000, false, false),
  ('Paneer Tikka', 2, 16000, true, true),
  ('Chicken 65', 2, 17000, false, false),
  ('Dal Makhani', 3, 13000, true, false),
  ('Butter Chicken', 3, 22000, false, true),
  ('Garlic Naan', 4, 6000, true, false),
];
final sampleNames = [for (final d in _dishes) d.$1];

final sampleMenu = Menu(
  categories: [
    for (final (i, name) in ['Thalis', 'Biryani', 'Starters', 'Main Course', 'Breads'].indexed)
      Category(id: 'c$i', name: name, sortOrder: i),
  ],
  dishes: [
    for (final (i, d) in _dishes.indexed)
      Dish(
        id: 'd$i',
        categoryId: 'c${d.$2}',
        name: d.$1,
        description: 'Freshly cooked with home-ground spices',
        pricePaise: d.$3,
        isVeg: d.$4,
        isSpecial: d.$5,
        isSoldOut: d.$1 == 'Egg Biryani',
        photoPath: null,
        sortOrder: i,
      ),
  ],
);

CustomerOrder sampleOrder(String code, OrderStatus status, {DateTime? readyBy}) => CustomerOrder(
  id: code,
  code: code,
  status: status,
  isDelivery: true,
  paymentMethod: 'upi',
  isPaid: false,
  address: '12 MG Road, 2nd floor',
  itemsPaise: 44000,
  deliveryFeePaise: 3000,
  totalPaise: 47000,
  createdAt: DateTime(2026, 12, 28),
  readyBy: readyBy,
  customerName: 'Asha',
  customerPhone: '9876543210',
);

ProviderContainer sampleContainer({bool signedIn = true}) => ProviderContainer(
  overrides: [
    menuProvider.overrideWith((ref) => Stream.value(MenuState(sampleMenu))),
    kitchenProvider.overrideWith(
      (ref) => Stream.value(
        const KitchenState(
          Kitchen(
            name: 'My Home Kitchen',
            tagline: '',
            isOpen: true,
            closedMessage: '',
            deliveryFeePaise: 3000,
            upiId: 'kitchen@upi',
            phone: '9876543210',
            address: '12 MG Road',
            hours: '11 am to 10 pm',
          ),
        ),
      ),
    ),
    customerProvider.overrideWith(
      (ref) => Stream.value(signedIn ? const Customer(name: 'Asha', email: 'asha@example.com') : null),
    ),
    ordersProvider.overrideWith(
      (ref) => Stream.value([
        sampleOrder('1230-0142', OrderStatus.preparing, readyBy: DateTime.now().add(const Duration(minutes: 18))),
        sampleOrder('1229-0101', OrderStatus.delivered),
        sampleOrder('1229-0099', OrderStatus.cancelled),
      ]),
    ),
    orderLinesProvider.overrideWith(
      (ref, id) async => const [
        OrderLine(name: 'Chicken Biryani', quantity: 2, linePaise: 44000),
        OrderLine(name: 'Butter Roti', quantity: 6, linePaise: 18000),
      ],
    ),
  ],
);
