import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';

@immutable
class Category {
  const Category({required this.id, required this.name, required this.sortOrder});

  factory Category.fromRow(Map<String, dynamic> row) =>
      Category(id: row['id'] as String, name: row['name'] as String, sortOrder: (row['sort_order'] as num).toInt());

  final String id;
  final String name;
  final int sortOrder;
}

@immutable
class Dish {
  const Dish({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.pricePaise,
    required this.isVeg,
    required this.isSpecial,
    required this.isSoldOut,
    required this.photoPath,
    required this.sortOrder,
  });

  factory Dish.fromRow(Map<String, dynamic> row) => Dish(
    id: row['id'] as String,
    categoryId: row['category_id'] as String,
    name: row['name'] as String,
    description: row['description'] as String? ?? '',
    pricePaise: (row['price_paise'] as num).toInt(),
    isVeg: row['is_veg'] as bool,
    isSpecial: row['is_special'] as bool? ?? false,
    isSoldOut: row['is_sold_out'] as bool? ?? false,
    photoPath: row['photo_path'] as String?,
    sortOrder: (row['sort_order'] as num).toInt(),
  );

  final String id;
  final String categoryId;
  final String name;
  final String description;
  final int pricePaise;
  final bool isVeg;
  final bool isSpecial;
  final bool isSoldOut;
  final String? photoPath;
  final int sortOrder;

  /// The price as rupees, e.g. "120" or "99.50".
  String get price {
    final whole = pricePaise ~/ 100;
    final paise = pricePaise % 100;
    return paise == 0 ? '$whole' : '$whole.${paise.toString().padLeft(2, '0')}';
  }
}

enum FoodType { all, veg, nonVeg }

@immutable
class Menu {
  const Menu({required this.categories, required this.dishes});

  final List<Category> categories;
  final List<Dish> dishes;

  List<Dish> dishesIn(String categoryId) => dishes.where((d) => d.categoryId == categoryId).toList();

  /// Only the veg or non-veg dishes, and the categories that have any.
  Menu ofType(FoodType type) {
    if (type == FoodType.all) return this;
    final kept = dishes.where((d) => d.isVeg == (type == FoodType.veg)).toList();
    final used = {for (final d in kept) d.categoryId};
    return Menu(categories: categories.where((c) => used.contains(c.id)).toList(), dishes: kept);
  }

  /// Dishes whose name or description contains [query], case-insensitively.
  List<Dish> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return dishes.where((d) => d.name.toLowerCase().contains(q) || d.description.toLowerCase().contains(q)).toList();
  }

  /// Only the categories that have at least one matching dish, in order.
  List<Category> categoriesWith(bool Function(Dish) keep) =>
      categories.where((c) => dishes.any((d) => d.categoryId == c.id && keep(d))).toList();
}

Menu _menuFromRows(List<Map<String, dynamic>> categories, List<Map<String, dynamic>> dishes) {
  int order(Map<String, dynamic> row) => (row['sort_order'] as num?)?.toInt() ?? 0;
  String name(Map<String, dynamic> row) => (row['name'] as String?) ?? '';
  final cats = [for (final c in categories) Category.fromRow(c)]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  final ds = [...dishes]
    ..sort((a, b) {
      final byOrder = order(a).compareTo(order(b));
      return byOrder != 0 ? byOrder : name(a).compareTo(name(b));
    });
  return Menu(categories: cats, dishes: [for (final d in ds) Dish.fromRow(d)]);
}

@immutable
class MenuState {
  const MenuState(this.menu, {this.offline = false});

  final Menu? menu;
  final bool offline;
}

const _cacheKey = 'menu_v1';

/// The menu, the same way [kitchenProvider] does it: the copy saved on the
/// phone first, then live rows, reconnecting on its own after a drop.
final menuProvider = StreamProvider<MenuState>((ref) async* {
  if (!Config.isConnected) {
    yield const MenuState(null);
    return;
  }
  final client = Supabase.instance.client;
  yield* watchMenu(
    prefs: await SharedPreferences.getInstance(),
    categories: () => client.from('categories').stream(primaryKey: ['id']),
    dishes: () => client.from('dishes').stream(primaryKey: ['id']),
  );
});

typedef MenuRows = Stream<List<Map<String, dynamic>>> Function();

/// Combines the two live tables into one menu, caches it, and keeps the last
/// known copy visible. If either table's stream drops, it reports the menu as
/// offline and ends with an error, which tells [menuProvider] to reconnect.
Stream<MenuState> watchMenu({
  required SharedPreferences prefs,
  required MenuRows categories,
  required MenuRows dishes,
}) {
  final controller = StreamController<MenuState>();
  List<Map<String, dynamic>>? cats;
  List<Map<String, dynamic>>? ds;
  Menu? latest;
  StreamSubscription<List<Map<String, dynamic>>>? catsSub;
  StreamSubscription<List<Map<String, dynamic>>>? dishesSub;
  var closed = false;

  void emitIfReady() {
    if (cats == null || ds == null || controller.isClosed) return;
    latest = _menuFromRows(cats!, ds!);
    controller.add(MenuState(latest));
    unawaited(prefs.setString(_cacheKey, jsonEncode({'categories': cats, 'dishes': ds})));
  }

  void dropped([Object? error]) {
    if (closed) return;
    closed = true;
    controller.add(MenuState(latest, offline: true));
    controller.addError(const _Reconnect());
    unawaited(controller.close());
  }

  controller.onListen = () {
    final cached = prefs.getString(_cacheKey);
    if (cached != null) {
      final saved = jsonDecode(cached) as Map<String, dynamic>;
      latest = _menuFromRows(
        (saved['categories'] as List).cast<Map<String, dynamic>>(),
        (saved['dishes'] as List).cast<Map<String, dynamic>>(),
      );
      controller.add(MenuState(latest));
    }
    catsSub = categories().listen(
      (rows) {
        cats = rows;
        emitIfReady();
      },
      onError: dropped,
      onDone: dropped,
    );
    dishesSub = dishes().listen(
      (rows) {
        ds = rows;
        emitIfReady();
      },
      onError: dropped,
      onDone: dropped,
    );
  };
  controller.onCancel = () async {
    closed = true;
    await catsSub?.cancel();
    await dishesSub?.cancel();
  };
  return controller.stream;
}

class _Reconnect implements Exception {
  const _Reconnect();
}
