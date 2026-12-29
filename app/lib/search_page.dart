import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'config.dart';
import 'menu.dart';
import 'menu_page.dart';
import 'order_pages.dart';
import 'theme.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  String _query = '';
  bool _vegOnly = false;

  @override
  Widget build(BuildContext context) {
    final menu = ref.watch(menuProvider).value?.menu;
    final theme = Theme.of(context);
    final q = _query.trim();
    bool keep(Dish d) => !_vegOnly || d.isVeg;
    final results = menu == null || q.isEmpty ? <Dish>[] : menu.search(q).where(keep).toList();

    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Text('Search', style: theme.textTheme.headlineMedium),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SearchBar(
                hintText: 'Search dishes, e.g. "paneer"',
                leading: const Icon(Icons.search, color: Brand.orange),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('Veg only'),
                    selected: _vegOnly,
                    onSelected: (on) => setState(() => _vegOnly = on),
                  ),
                ],
              ),
            ),
            Expanded(
              child: menu == null && Config.isConnected
                  ? const Center(child: CircularProgressIndicator())
                  : !Config.isConnected
                  ? const _Hint('Search works once a kitchen is connected.')
                  : q.isEmpty
                  ? const _Hint('Type to find a dish.')
                  : results.isEmpty
                  ? _Hint('Nothing matches "$q".')
                  : ListView(
                      padding: const EdgeInsets.only(top: 8, bottom: 96),
                      children: [for (final d in results) DishCard(d)],
                    ),
            ),
          ],
        ),
        const Align(alignment: Alignment.bottomCenter, child: CartBar()),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(40),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search, size: 44, color: Theme.of(context).colorScheme.outlineVariant),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    ),
  );
}
