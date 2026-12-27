import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'menu.dart';

@immutable
class CartLine {
  const CartLine({required this.dish, required this.quantity});

  final Dish dish;
  final int quantity;

  int get linePaise => dish.pricePaise * quantity;

  CartLine withQuantity(int q) => CartLine(dish: dish, quantity: q);
}

@immutable
class Cart {
  const Cart(this.lines);

  final List<CartLine> lines;

  int get count => lines.fold(0, (sum, l) => sum + l.quantity);
  int get itemsPaise => lines.fold(0, (sum, l) => sum + l.linePaise);
  bool get isEmpty => lines.isEmpty;

  int quantityOf(String dishId) => lines.where((l) => l.dish.id == dishId).fold(0, (sum, l) => sum + l.quantity);

  /// The cart as the order function expects it: dish ids and quantities only.
  List<Map<String, dynamic>> toItems() => [
    for (final l in lines) {'dish_id': l.dish.id, 'quantity': l.quantity},
  ];
}

class CartNotifier extends Notifier<Cart> {
  SharedPreferences? _prefs;

  @override
  Cart build() {
    _load();
    return const Cart([]);
  }

  Future<void> _load() async {
    _prefs = await SharedPreferences.getInstance();
    final saved = _prefs!.getString(_key);
    if (saved == null) return;
    final rows = (jsonDecode(saved) as List).cast<Map<String, dynamic>>();
    state = Cart([
      for (final r in rows)
        CartLine(dish: Dish.fromRow(r['dish'] as Map<String, dynamic>), quantity: r['quantity'] as int),
    ]);
  }

  static const _key = 'cart_v1';

  void _save() {
    _prefs?.setString(
      _key,
      jsonEncode([
        for (final l in state.lines)
          {
            'quantity': l.quantity,
            'dish': {
              'id': l.dish.id,
              'category_id': l.dish.categoryId,
              'name': l.dish.name,
              'description': l.dish.description,
              'price_paise': l.dish.pricePaise,
              'is_veg': l.dish.isVeg,
              'is_special': l.dish.isSpecial,
              'is_sold_out': l.dish.isSoldOut,
              'photo_path': l.dish.photoPath,
              'sort_order': l.dish.sortOrder,
            },
          },
      ]),
    );
  }

  void setQuantity(Dish dish, int quantity) {
    final q = quantity.clamp(0, 50);
    final lines = [...state.lines];
    final at = lines.indexWhere((l) => l.dish.id == dish.id);
    if (q == 0) {
      if (at >= 0) lines.removeAt(at);
    } else if (at >= 0) {
      lines[at] = lines[at].withQuantity(q);
    } else {
      lines.add(CartLine(dish: dish, quantity: q));
    }
    state = Cart(lines);
    _save();
  }

  void add(Dish dish) => setQuantity(dish, state.quantityOf(dish.id) + 1);

  void clear() {
    state = const Cart([]);
    _save();
  }

  /// Drops lines for dishes that have left the menu or sold out, so the cart
  /// never holds something that can no longer be ordered. Returns what it removed.
  List<String> reconcile(Menu menu) {
    final removed = <String>[];
    final lines = <CartLine>[];
    for (final line in state.lines) {
      final current = menu.dishes.where((d) => d.id == line.dish.id);
      if (current.isEmpty || current.first.isSoldOut) {
        removed.add(line.dish.name);
      } else {
        lines.add(CartLine(dish: current.first, quantity: line.quantity));
      }
    }
    if (removed.isNotEmpty) {
      state = Cart(lines);
      _save();
    }
    return removed;
  }
}

final cartProvider = NotifierProvider<CartNotifier, Cart>(CartNotifier.new);
