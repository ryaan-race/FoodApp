import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'cart.dart';
import 'config.dart';
import 'kitchen.dart';
import 'menu.dart';
import 'order_pages.dart';
import 'theme.dart';
import 'widgets.dart';

/// What the customer is filtering the menu by.
class MenuView {
  const MenuView({this.query = '', this.type = FoodType.all, this.categoryId});

  final String query;
  final FoodType type;
  final String? categoryId;

  MenuView copyWith({String? query, FoodType? type, String? categoryId, bool clearCategory = false}) => MenuView(
    query: query ?? this.query,
    type: type ?? this.type,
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
    final fullMenu = menuState?.menu;
    final view = _view;

    if (fullMenu == null) {
      if (menuState?.offline ?? false) return const EmptyNote('Could not load the menu. Trying again…');
      if (!Config.isConnected) {
        return const _BrandScaffold(
          child: EmptyNote('Test version. The menu will appear once a kitchen is connected.'),
        );
      }
      return const Center(
        child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()),
      );
    }

    final menu = fullMenu.ofType(view.type);
    final categoryId = menu.categories.any((c) => c.id == view.categoryId) ? view.categoryId : null;
    final kitchen = kitchenState?.kitchen;
    final searching = view.query.trim().isNotEmpty;
    final results = searching ? menu.search(view.query) : const <Dish>[];
    final specials = menu.dishes.where((d) => d.isSpecial && !d.isSoldOut).toList();
    final sections = [
      if (categoryId == null && specials.isNotEmpty) ("Today's specials", specials),
      for (final category in menu.categories)
        if (categoryId == null || category.id == categoryId)
          if (menu.dishesIn(category.id) case final list when list.isNotEmpty) (category.name, list),
    ];

    return Stack(
      children: [
        CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(child: _TopBar(kitchen: kitchen)),
            if (kitchen != null && !searching)
              SliverToBoxAdapter(
                key: const ValueKey('hero'),
                child: _Hero(
                  kitchen: kitchen,
                  // The kitchen's own best dish, not a stock picture.
                  dish: specials.firstOrNull ?? menu.dishes.firstOrNull,
                ),
              ),
            // Keyed, so typing keeps its place when the hero goes away.
            SliverToBoxAdapter(
              key: const ValueKey('search'),
              child: _SearchRow(view: view, onChanged: (v) => setState(() => _view = v)),
            ),
            if (menuState?.offline ?? false)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Notice('Showing the saved menu. Reconnecting…'),
                ),
              ),
            if (searching)
              results.isEmpty
                  ? SliverToBoxAdapter(child: EmptyNote('Nothing matches "${view.query.trim()}".'))
                  : _DishList(results)
            else ...[
              if (menu.categories.isNotEmpty)
                PinnedHeaderSliver(
                  child: _CategoryStrip(
                    menu: menu,
                    selected: categoryId,
                    onSelected: (id) =>
                        setState(() => _view = view.copyWith(categoryId: id, clearCategory: id == null)),
                  ),
                ),
              for (final (title, dishes) in sections) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 2),
                  sliver: SliverToBoxAdapter(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
                ),
                _DishList(dishes),
              ],
              if (sections.isEmpty) const SliverToBoxAdapter(child: EmptyNote('No dishes to show here right now.')),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
        const Align(alignment: Alignment.bottomCenter, child: CartBar()),
      ],
    );
  }
}

/// Keeps the top bar visible on the test-version message.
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
    final logo = dishPhotoUrl(kitchen?.logoPath);
    final ours = Image.asset('assets/logo.png', width: 38, height: 38, excludeFromSemantics: true);
    final dark = ref.watch(themeProvider) == ThemeMode.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 10, 4),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: logo == null
                ? ours
                : CachedNetworkImage(
                    imageUrl: logo,
                    width: 38,
                    height: 38,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => ours,
                    errorWidget: (_, _, _) => ours,
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              kitchen?.name ?? 'Deepu Kitchen',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            onPressed: () => ref.read(themeProvider.notifier).toggle(),
            tooltip: dark ? 'Use light colours' : 'Use dark colours',
            icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.kitchen, required this.dish});

  final Kitchen kitchen;
  final Dish? dish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final open = kitchen.isOpen;
    final statusColor = open ? colors.secondary : colors.error;
    final closed = kitchen.closedMessage.isNotEmpty ? kitchen.closedMessage : 'Closed now';
    return LayoutBuilder(
      builder: (context, box) => ClipRect(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 208),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              if (dish != null)
                Positioned(
                  right: -64,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: DishImage(
                      name: dish!.name,
                      isVeg: dish!.isVeg,
                      url: dishPhotoUrl(dish!.photoPath),
                      size: 206,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 0, 12),
                child: SizedBox(
                  // Leaves the visible part of the plate clear.
                  width: box.maxWidth - 178,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        kitchen.tagline.isNotEmpty ? kitchen.tagline : 'Cooked at home, today.',
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: Brand.condensed,
                          fontWeight: FontWeight.w800,
                          fontSize: 36,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 6, right: 8),
                            child: Icon(Icons.circle, size: 9, color: statusColor),
                          ),
                          Expanded(
                            child: Text(
                              open ? 'Open now' : closed,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: statusColor, fontWeight: FontWeight.w700, fontSize: 16),
                            ),
                          ),
                        ],
                      ),
                      if (kitchen.hours.isNotEmpty)
                        Text(
                          kitchen.hours,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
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
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Column(
        children: [
          SearchBar(
            hintText: 'Search dishes',
            leading: Icon(Icons.search, color: colors.onSurfaceVariant),
            onChanged: (q) => onChanged(view.copyWith(query: q)),
            constraints: const BoxConstraints(minHeight: 50),
            padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14)),
          ),
          const SizedBox(height: 10),
          _TypeSwitch(
            selected: view.type,
            onSelected: (type) => onChanged(view.copyWith(type: type)),
          ),
        ],
      ),
    );
  }
}

/// All, veg or non-veg: three equal parts of one bar.
class _TypeSwitch extends StatelessWidget {
  const _TypeSwitch({required this.selected, required this.onSelected});

  final FoodType selected;
  final ValueChanged<FoodType> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget part(FoodType type, String label) {
      final on = type == selected;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: Material(
            color: on ? colors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () => onSelected(type),
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 44,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (type != FoodType.all) ...[
                      ExcludeSemantics(child: VegMark(isVeg: type == FoodType.veg, size: 14)),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: on ? colors.onSurface : colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: colors.surfaceContainerHighest, borderRadius: BorderRadius.circular(13)),
      child: Row(children: [part(FoodType.all, 'All'), part(FoodType.veg, 'Veg'), part(FoodType.nonVeg, 'Non-veg')]),
    );
  }
}

/// The categories as small dishes in a row, which stay on screen.
class _CategoryStrip extends StatelessWidget {
  const _CategoryStrip({required this.menu, required this.selected, required this.onSelected});

  final Menu menu;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget bowl(String label, Dish? dish, {required bool on, required VoidCallback onTap}) => Semantics(
      button: true,
      selected: on,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 84,
          child: Column(
            children: [
              Container(
                width: 68,
                height: 68,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: on ? colors.primary : Colors.transparent, width: 2.5),
                ),
                child: dish == null
                    ? null
                    : ClipOval(
                        child: DishImage(
                          name: dish.name,
                          isVeg: dish.isVeg,
                          url: dishPhotoUrl(dish.photoPath),
                          size: 58,
                        ),
                      ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: on ? colors.onSurface : colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return ColoredBox(
      color: colors.surface,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            bowl('All', menu.dishes.firstOrNull, on: selected == null, onTap: () => onSelected(null)),
            for (final c in menu.categories)
              bowl(
                c.name,
                menu.dishesIn(c.id).firstOrNull,
                on: selected == c.id,
                onTap: () => onSelected(selected == c.id ? null : c.id),
              ),
          ],
        ),
      ),
    );
  }
}

class _DishList extends StatelessWidget {
  const _DishList(this.dishes);

  final List<Dish> dishes;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    sliver: SliverList.separated(
      itemCount: dishes.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) => DishRow(dishes[i]),
    ),
  );
}

class DishRow extends ConsumerWidget {
  const DishRow(this.dish, {super.key});

  final Dish dish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final quantity = ref.watch(cartProvider.select((c) => c.quantityOf(dish.id)));
    final cart = ref.read(cartProvider.notifier);
    final image = DishImage(name: dish.name, isVeg: dish.isVeg, url: dishPhotoUrl(dish.photoPath));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          dish.isSoldOut ? Opacity(opacity: 0.4, child: image) : image,
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DishText(dish),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: Text('₹${dish.price}', style: theme.textTheme.titleMedium)),
                    if (dish.isSoldOut)
                      SizedBox(
                        height: 44,
                        child: Center(
                          child: Text(
                            'Sold out',
                            style: TextStyle(color: colors.error, fontWeight: FontWeight.w700),
                          ),
                        ),
                      )
                    else
                      AddButton(
                        name: dish.name,
                        quantity: quantity,
                        onChanged: (q) => quantity == 0 ? cart.add(dish) : cart.setQuantity(dish, q),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Name and description in three lines at most, so every row is the same
/// height: a name that needs two lines leaves one for the description.
class _DishText extends StatelessWidget {
  const _DishText(this.dish);

  final Dish dish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final name = theme.textTheme.titleMedium!.copyWith(height: 1.2);
    final about = theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.25);
    const markWidth = 23.0;
    return LayoutBuilder(
      builder: (context, box) {
        TextPainter measure(String text, TextStyle style) => TextPainter(
          text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout(maxWidth: box.maxWidth - markWidth);
        final title = measure(dish.name, name);
        final wraps = title.computeLineMetrics().length > 1;
        final height = title.preferredLineHeight + 3 + 2 * measure('x', about).preferredLineHeight + 4;
        title.dispose();
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: VegMark(isVeg: dish.isVeg),
                  ),
                  const SizedBox(width: markWidth - 15),
                  Expanded(
                    child: Text(dish.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: name),
                  ),
                ],
              ),
              if (dish.description.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(dish.description, maxLines: wraps ? 1 : 2, overflow: TextOverflow.ellipsis, style: about),
              ],
            ],
          ),
        );
      },
    );
  }
}
