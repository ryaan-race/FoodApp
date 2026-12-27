import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/cart.dart';
import 'package:orders/menu.dart';
import 'package:shared_preferences/shared_preferences.dart';

Dish dish(String id, {int price = 10000, bool soldOut = false}) => Dish.fromRow({
  'id': id,
  'category_id': 'c',
  'name': 'Dish $id',
  'description': '',
  'price_paise': price,
  'is_veg': true,
  'is_special': false,
  'is_sold_out': soldOut,
  'photo_path': null,
  'sort_order': 1,
});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  ProviderContainer container() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c;
  }

  test('adding, raising and clearing a cart tracks count and total', () {
    final c = container();
    final cart = c.read(cartProvider.notifier);
    cart.add(dish('a', price: 12000));
    cart.add(dish('a', price: 12000));
    cart.add(dish('b', price: 2000));
    final state = c.read(cartProvider);
    expect(state.count, 3);
    expect(state.itemsPaise, 26000);
    expect(state.quantityOf('a'), 2);
    expect(state.toItems(), [
      {'dish_id': 'a', 'quantity': 2},
      {'dish_id': 'b', 'quantity': 1},
    ]);
    cart.clear();
    expect(c.read(cartProvider).isEmpty, isTrue);
  });

  test('setting a quantity to zero removes the line, and 50 is the cap', () {
    final c = container();
    final cart = c.read(cartProvider.notifier);
    cart.setQuantity(dish('a'), 3);
    cart.setQuantity(dish('a'), 0);
    expect(c.read(cartProvider).quantityOf('a'), 0);
    cart.setQuantity(dish('a'), 99);
    expect(c.read(cartProvider).quantityOf('a'), 50);
  });

  test('reconcile drops a dish that has sold out or left the menu', () {
    final c = container();
    final cart = c.read(cartProvider.notifier);
    cart.add(dish('keep'));
    cart.add(dish('soldout'));
    cart.add(dish('gone'));
    final menu = Menu(categories: const [], dishes: [dish('keep'), dish('soldout', soldOut: true)]);
    final removed = cart.reconcile(menu);
    expect(removed, containsAll(['Dish soldout', 'Dish gone']));
    expect(c.read(cartProvider).lines.map((l) => l.dish.id), ['keep']);
  });
}
