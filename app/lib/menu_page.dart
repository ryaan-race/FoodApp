import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'cart.dart';
import 'config.dart';
import 'kitchen.dart';
import 'menu.dart';
import 'nav.dart';
import 'order_pages.dart';
import 'theme.dart';
import 'widgets.dart';

/// What the customer is filtering the menu by.
class MenuView {
  const MenuView({this.query = '', this.vegOnly = false, this.categoryId});

  final String query;
  final bool vegOnly;
  final String? categoryId;

  MenuView copyWith({String? query, bool? vegOnly, String? categoryId, bool clearCategory = false}) => MenuView(
    query: query ?? this.query,
    vegOnly: vegOnly ?? this.vegOnly,
    categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
  );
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
    final menuState = ref.watch(menuProvider).value;
    final kitchenState = ref.watch(kitchenProvider).value;
    final menu = menuState?.menu;
    final view = _view;

    if (menu == null) {
      if (menuState?.offline ?? false) return const _Centered('Could not load the menu. Trying again…');
      if (!Config.isConnected) {
        return const _BrandScaffold(
          child: _Centered('Test version. The menu will appear once a kitchen is connected.'),
        );
      }
      return const Center(
        child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()),
      );
    }

    bool keep(Dish d) => !view.vegOnly || d.isVeg;
    final searching = view.query.trim().isNotEmpty;
    final results = searching ? menu.search(view.query).where(keep).toList() : const <Dish>[];
    final specials = menu.dishes.where((d) => d.isSpecial && keep(d) && !d.isSoldOut).toList();
    final shownCategories = view.categoryId == null
        ? menu.categories
        : menu.categories.where((c) => c.id == view.categoryId).toList();

    return Stack(
      children: [
        Column(
          children: [
            _TopBar(kitchen: kitchenState?.kitchen),
            _SearchRow(view: view, onChanged: (v) => setState(() => _view = v)),
            if (menuState?.offline ?? false) const _Banner('Showing the saved menu. Reconnecting…'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  if (searching)
                    ..._searchResults(results, view)
                  else ...[
                    if (kitchenState?.kitchen != null)
                      _Hero(
                        kitchen: kitchenState!.kitchen!,
                        vegOnly: view.vegOnly,
                        onVegChanged: (on) => setState(() => _view = view.copyWith(vegOnly: on)),
                      ),
                    _CategoryChips(
                      categories: menu.categories,
                      selected: view.categoryId,
                      onSelected: (id) =>
                          setState(() => _view = view.copyWith(categoryId: id, clearCategory: id == null)),
                    ),
                    if (view.categoryId == null && specials.isNotEmpty) _Specials(specials),
                    for (final category in shownCategories)
                      if (menu.dishesIn(category.id).where(keep).toList() case final list when list.isNotEmpty)
                        _Section(category.name, list),
                    if (shownCategories.every((c) => menu.dishesIn(c.id).where(keep).isEmpty))
                      const _Centered('No dishes to show here right now.'),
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

  List<Widget> _searchResults(List<Dish> results, MenuView view) {
    if (results.isEmpty) return [_Centered('Nothing matches "${view.query.trim()}".')];
    return [const SizedBox(height: 8), for (final dish in results) DishCard(dish)];
  }
}

/// A minimal scaffold-like wrapper so the test-version message still shows the
/// brand strip at the top.
class _BrandScaffold extends StatelessWidget {
  const _BrandScaffold({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      const _TopBar(kitchen: null),
      Expanded(child: child),
    ],
  );
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.kitchen});

  final Kitchen? kitchen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final name = kitchen?.name ?? 'Home Kitchen';
    final open = kitchen?.isOpen ?? false;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(gradient: Brand.heroGradient, shape: BoxShape.circle),
            child: const Icon(Icons.soup_kitchen, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'ORDER FROM',
                      style: TextStyle(
                        color: Brand.orange,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          if (kitchen != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: open ? Brand.green : theme.colorScheme.outline,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    open ? 'Open' : 'Closed',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: open ? Brand.greenDark : theme.colorScheme.outline,
                    ),
                  ),
                ],
              ),
            ),
          IconButton(
            onPressed: () => ref.read(tabProvider.notifier).go(Tabs.account),
            icon: const CircleAvatar(
              radius: 18,
              backgroundColor: Brand.orangeSoft,
              child: Icon(Icons.person, color: Brand.orangeDark, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({required this.view, required this.onChanged});

  final MenuView view;
  final ValueChanged<MenuView> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: SearchBar(
        hintText: 'Search for dishes…',
        leading: const Icon(Icons.search, color: Brand.orange),
        onChanged: (q) => onChanged(view.copyWith(query: q)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14)),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.kitchen, required this.vegOnly, required this.onVegChanged});

  final Kitchen kitchen;
  final bool vegOnly;
  final ValueChanged<bool> onVegChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final open = kitchen.isOpen;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 118,
              width: double.infinity,
              decoration: const BoxDecoration(gradient: Brand.heroGradient),
              padding: const EdgeInsets.all(16),
              child: Stack(
                children: [
                  Positioned(
                    right: 2,
                    top: -2,
                    child: Text(
                      '🍲',
                      style: TextStyle(
                        fontSize: 56,
                        shadows: [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 10,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Text(
                      kitchen.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (kitchen.tagline.isNotEmpty)
                          Text(
                            kitchen.tagline,
                            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        _StatusPill(open: open, closedMessage: kitchen.closedMessage),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _VegToggle(value: vegOnly, onChanged: onVegChanged),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.open, required this.closedMessage});
  final bool open;
  final String closedMessage;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: open ? Brand.greenSoft : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            open ? Icons.circle : Icons.schedule,
            size: 9,
            color: open ? Brand.green : Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(width: 6),
          Text(
            open ? 'Open now' : (closedMessage.isNotEmpty ? closedMessage : 'Closed now'),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              color: open ? Brand.greenDark : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _VegToggle extends StatelessWidget {
  const _VegToggle({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'VEG',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Brand.greenDark),
        ),
        const SizedBox(width: 4),
        Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: Colors.white,
          activeTrackColor: Brand.green,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ],
    );
  }
}

class _CategoryChips extends StatelessWidget {
  const _CategoryChips({required this.categories, required this.selected, required this.onSelected});

  final List<Category> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('All'),
              selected: selected == null,
              onSelected: (_) => onSelected(null),
            ),
          ),
          for (final c in categories)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(c.name),
                selected: selected == c.id,
                onSelected: (_) => onSelected(selected == c.id ? null : c.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _Specials extends StatelessWidget {
  const _Specials(this.dishes);

  final List<Dish> dishes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader("Today's specials"),
        SizedBox(
          height: 198,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: dishes.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _SpecialCard(dishes[i]),
          ),
        ),
      ],
    );
  }
}

class _SpecialCard extends ConsumerWidget {
  const _SpecialCard(this.dish);

  final Dish dish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cart = ref.read(cartProvider.notifier);
    final quantity = ref.watch(cartProvider.select((c) => c.quantityOf(dish.id)));
    return SizedBox(
      width: 150,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                DishThumb(url: dishPhotoUrl(dish.photoPath), gradientKey: dish.id, width: 150, height: 104, radius: 0),
                const Positioned(top: 8, left: 8, child: Pill('BESTSELLER', color: Brand.amber, filled: true)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      VegMark(isVeg: dish.isVeg, size: 13),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          dish.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '₹${dish.price}',
                          style: theme.textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _MiniAdd(
                        dish: dish,
                        quantity: quantity,
                        onAdd: () => cart.add(dish),
                        onRemove: () => cart.setQuantity(dish, quantity - 1),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniAdd extends StatelessWidget {
  const _MiniAdd({required this.dish, required this.quantity, required this.onAdd, required this.onRemove});
  final Dish dish;
  final int quantity;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) {
    if (quantity == 0) {
      return InkWell(
        onTap: onAdd,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Brand.greenSoft,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFD6E9DF)),
          ),
          child: const Text(
            'ADD',
            style: TextStyle(color: Brand.greenDark, fontWeight: FontWeight.w800, fontSize: 13, letterSpacing: 0.5),
          ),
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _sq(Icons.remove, onRemove),
        SizedBox(
          width: 22,
          child: Text(
            '$quantity',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        _sq(Icons.add, quantity >= 50 ? null : onAdd),
      ],
    );
  }

  Widget _sq(IconData icon, VoidCallback? onTap) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: Brand.green, borderRadius: BorderRadius.circular(6)),
      child: Icon(icon, size: 16, color: Colors.white),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.dishes);

  final String title;
  final List<Dish> dishes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [SectionHeader(title), for (final dish in dishes) DishCard(dish)],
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
    final cart = ref.read(cartProvider.notifier);
    return Opacity(
      opacity: dish.isSoldOut ? 0.55 : 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: theme.colorScheme.outlineVariant)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        VegMark(isVeg: dish.isVeg),
                        if (dish.isSpecial && !dish.isSoldOut) ...[
                          const SizedBox(width: 8),
                          const Flexible(
                            child: Text(
                              '★ Bestseller',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Color(0xFFDB7B00), fontWeight: FontWeight.w800, fontSize: 11.5),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(dish.name, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 3),
                    Text('₹${dish.price}', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    if (dish.description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        dish.description,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 14),
              SizedBox(
                width: 112,
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.bottomCenter,
                      children: [
                        DishThumb(url: url, gradientKey: dish.id, size: 112),
                        Positioned(
                          bottom: -12,
                          child: dish.isSoldOut
                              ? const Pill('Sold out', color: Brand.nonVeg, filled: true)
                              : _AddButton(
                                  quantity: quantity,
                                  onAdd: () => cart.add(dish),
                                  onRemove: () => cart.setQuantity(dish, quantity - 1),
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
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

/// White pill "ADD" that becomes a −/qty/+ stepper, overlapping the photo.
class _AddButton extends StatelessWidget {
  const _AddButton({required this.quantity, required this.onAdd, required this.onRemove});

  final int quantity;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final shadow = [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 10, offset: const Offset(0, 4))];
    if (quantity == 0) {
      return Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onAdd,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            width: 92,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: const Color(0xFFD6E9DF)),
              boxShadow: shadow,
            ),
            child: const Text(
              'ADD',
              style: TextStyle(color: Brand.greenDark, fontWeight: FontWeight.w800, fontSize: 15, letterSpacing: 1),
            ),
          ),
        ),
      );
    }
    return Container(
      width: 92,
      decoration: BoxDecoration(color: Brand.green, borderRadius: BorderRadius.circular(11), boxShadow: shadow),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _StepIcon(Icons.remove, onRemove),
          Text(
            '$quantity',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
          ),
          _StepIcon(Icons.add, quantity >= 50 ? null : onAdd),
        ],
      ),
    );
  }
}

class _StepIcon extends StatelessWidget {
  const _StepIcon(this.icon, this.onTap);
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
      child: Icon(icon, size: 16, color: Colors.white),
    ),
  );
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
