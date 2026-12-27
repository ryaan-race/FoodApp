import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'cart.dart';
import 'config.dart';
import 'menu.dart';
import 'order_pages.dart';

/// What the customer is filtering the menu by.
class MenuView {
  const MenuView({this.query = '', this.vegOnly = false});

  final String query;
  final bool vegOnly;

  MenuView copyWith({String? query, bool? vegOnly}) =>
      MenuView(query: query ?? this.query, vegOnly: vegOnly ?? this.vegOnly);
}

String? dishPhotoUrl(String? path) {
  if (path == null || !Config.isConnected) return null;
  return Supabase.instance.client.storage.from('menu').getPublicUrl(path);
}

class MenuPage extends ConsumerStatefulWidget {
  const MenuPage({super.key});

  @override
  ConsumerState<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends ConsumerState<MenuPage> {
  MenuView _view = const MenuView();

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(menuProvider).value;
    final menu = state?.menu;
    final view = _view;

    if (menu == null) {
      if (state?.offline ?? false) {
        return const _Centered('Could not load the menu. Trying again…');
      }
      if (!Config.isConnected) {
        return const _Centered('Test version. The menu will appear once a kitchen is connected.');
      }
      return const Center(
        child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()),
      );
    }

    bool keep(Dish d) => !view.vegOnly || d.isVeg;
    final searching = view.query.trim().isNotEmpty;
    final results = searching ? menu.search(view.query).where(keep).toList() : const <Dish>[];
    final specials = menu.dishes.where((d) => d.isSpecial && keep(d)).toList();

    return Stack(
      children: [
        Column(
          children: [
            _MenuBar(view: view, onChanged: (v) => setState(() => _view = v)),
            if (state?.offline ?? false) const _Banner('Showing the saved menu. Reconnecting…'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  if (searching)
                    ..._searchResults(context, results, view)
                  else ...[
                    if (specials.isNotEmpty) _Section('Today\'s specials', specials),
                    for (final category in menu.categories)
                      if (menu.dishesIn(category.id).where(keep).toList() case final list when list.isNotEmpty)
                        _Section(category.name, list),
                    if (menu.categories.every((c) => menu.dishesIn(c.id).where(keep).isEmpty))
                      const _Centered('No vegetarian dishes right now.'),
                  ],
                ],
              ),
            ),
          ],
        ),
        const Align(alignment: Alignment.bottomCenter, child: CartBar()),
      ],
    );
  }

  List<Widget> _searchResults(BuildContext context, List<Dish> results, MenuView view) {
    if (results.isEmpty) {
      return [_Centered('Nothing matches "${view.query.trim()}".')];
    }
    return [for (final dish in results) DishCard(dish)];
  }
}

class _MenuBar extends StatelessWidget {
  const _MenuBar({required this.view, required this.onChanged});

  final MenuView view;
  final ValueChanged<MenuView> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: SearchBar(
              hintText: 'Search dishes',
              leading: const Icon(Icons.search),
              onChanged: (q) => onChanged(view.copyWith(query: q)),
            ),
          ),
          FilterChip(
            label: const Text('Veg'),
            selected: view.vegOnly,
            onSelected: (on) => onChanged(view.copyWith(vegOnly: on)),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.dishes);

  final String title;
  final List<Dish> dishes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        for (final dish in dishes) DishCard(dish),
      ],
    );
  }
}

class DishCard extends ConsumerWidget {
  const DishCard(this.dish, {super.key});

  final Dish dish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final url = dishPhotoUrl(dish.photoPath);
    final quantity = ref.watch(cartProvider.select((c) => c.quantityOf(dish.id)));
    return Opacity(
      opacity: dish.isSoldOut ? 0.6 : 1,
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              _Thumb(url: url, isVeg: dish.isVeg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Row(
                      spacing: 6,
                      children: [
                        _VegDot(isVeg: dish.isVeg),
                        Expanded(child: Text(dish.name, style: theme.textTheme.titleMedium)),
                      ],
                    ),
                    if (dish.description.isNotEmpty)
                      Text(
                        dish.description,
                        style: theme.textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    Row(
                      spacing: 8,
                      children: [
                        Text('₹${dish.price}', style: theme.textTheme.titleMedium),
                        if (dish.isSpecial && !dish.isSoldOut) _Pill('Special', color: theme.colorScheme.primary),
                        if (dish.isSoldOut) _Pill('Sold out', color: theme.colorScheme.outline),
                        const Spacer(),
                        if (!dish.isSoldOut) _AddButton(dish: dish, quantity: quantity),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddButton extends ConsumerWidget {
  const _AddButton({required this.dish, required this.quantity});

  final Dish dish;
  final int quantity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.read(cartProvider.notifier);
    if (quantity == 0) {
      return OutlinedButton(onPressed: () => cart.add(dish), child: const Text('Add'));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        IconButton.filledTonal(
          onPressed: () => cart.setQuantity(dish, quantity - 1),
          icon: const Icon(Icons.remove),
          visualDensity: VisualDensity.compact,
        ),
        SizedBox(
          width: 24,
          child: Text('$quantity', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        ),
        IconButton.filledTonal(
          onPressed: quantity >= 50 ? null : () => cart.add(dish),
          icon: const Icon(Icons.add),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.url, required this.isVeg});

  final String? url;
  final bool isVeg;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: 72,
      height: 72,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Icon(Icons.restaurant, color: Theme.of(context).colorScheme.outline),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: url == null
          ? placeholder
          : CachedNetworkImage(
              imageUrl: url!,
              width: 72,
              height: 72,
              fit: BoxFit.cover,
              placeholder: (_, _) => placeholder,
              errorWidget: (_, _, _) => placeholder,
            ),
    );
  }
}

class _VegDot extends StatelessWidget {
  const _VegDot({required this.isVeg});

  final bool isVeg;

  @override
  Widget build(BuildContext context) {
    final color = isVeg ? const Color(0xFF1F6B3A) : const Color(0xFFA3161A);
    return Semantics(
      label: isVeg ? 'Vegetarian' : 'Non-vegetarian',
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 2),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Center(
          child: Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

class _Centered extends StatelessWidget {
  const _Centered(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(48),
      child: Center(child: Text(text, textAlign: TextAlign.center)),
    );
  }
}
