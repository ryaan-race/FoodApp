import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/kitchen.dart';
import 'package:orders/menu.dart';
import 'package:orders/menu_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> cat(String id, String name, int order) => {
  'id': id,
  'name': name,
  'sort_order': order,
  'is_hidden': false,
};

Map<String, dynamic> dishRow(
  String id,
  String catId,
  String name, {
  int price = 10000,
  bool veg = true,
  bool special = false,
  bool soldOut = false,
  int order = 1,
  String desc = '',
}) => {
  'id': id,
  'category_id': catId,
  'name': name,
  'description': desc,
  'price_paise': price,
  'is_veg': veg,
  'is_special': special,
  'is_sold_out': soldOut,
  'photo_path': null,
  'sort_order': order,
};

void main() {
  test('Dish.price shows whole and part rupees', () {
    expect(Dish.fromRow(dishRow('d', 'c', 'x', price: 12000)).price, '120');
    expect(Dish.fromRow(dishRow('d', 'c', 'x', price: 9950)).price, '99.50');
    expect(Dish.fromRow(dishRow('d', 'c', 'x', price: 9905)).price, '99.05');
  });

  test('Menu search matches name and description, ignoring case', () {
    final menu = Menu(
      categories: [Category.fromRow(cat('c', 'Thali', 1))],
      dishes: [
        Dish.fromRow(dishRow('1', 'c', 'Veg Thali')),
        Dish.fromRow(dishRow('2', 'c', 'Samosa', desc: 'Crispy potato')),
      ],
    );
    expect(menu.search('thali').map((d) => d.name), ['Veg Thali']);
    expect(menu.search('POTATO').map((d) => d.name), ['Samosa']);
    expect(menu.search('  '), isEmpty);
  });

  test('watchMenu waits for both tables, then caches the combined menu', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final categories = StreamController<List<Map<String, dynamic>>>();
    final dishes = StreamController<List<Map<String, dynamic>>>();
    addTearDown(() {
      categories.close();
      dishes.close();
    });

    final states = <MenuState>[];
    final sub = watchMenu(
      prefs: prefs,
      categories: () => categories.stream,
      dishes: () => dishes.stream,
    ).listen(states.add, onError: (_) {});
    addTearDown(sub.cancel);

    categories.add([cat('c1', 'Thali', 1)]);
    await pumpEventQueue();
    expect(states, isEmpty, reason: 'nothing shows until dishes have arrived too');

    dishes.add([dishRow('d2', 'c1', 'Beta', order: 2), dishRow('d1', 'c1', 'Alpha', order: 1)]);
    await pumpEventQueue();
    expect(states, hasLength(1));
    expect(states.single.menu!.dishes.map((d) => d.name), ['Alpha', 'Beta'], reason: 'sorted by order');
    expect(states.single.offline, isFalse);

    final saved = jsonDecode(prefs.getString('menu_v1')!) as Map<String, dynamic>;
    expect((saved['dishes'] as List), hasLength(2));
  });

  test('watchMenu shows the saved menu first, then goes offline when a stream drops', () async {
    SharedPreferences.setMockInitialValues({
      'menu_v1': jsonEncode({
        'categories': [cat('c1', 'Thali', 1)],
        'dishes': [dishRow('d1', 'c1', 'Veg Thali')],
      }),
    });
    final prefs = await SharedPreferences.getInstance();

    final states = <MenuState>[];
    Object? error;
    final done = Completer<void>();
    watchMenu(
      prefs: prefs,
      categories: () => const Stream.empty(), // closes at once
      dishes: () => const Stream.empty(),
    ).listen(states.add, onError: (Object e) => error = e, onDone: done.complete);
    await done.future;

    expect(states.first.menu!.dishes.single.name, 'Veg Thali', reason: 'the saved copy shows at once');
    expect(states.last.offline, isTrue);
    expect(error, isNotNull, reason: 'it ends by asking the provider to reconnect');
  });

  void sizePhone(WidgetTester t, {double width = 420}) {
    t.view.physicalSize = Size(width, 2200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  Widget wrap(List<MenuState> stream) => ProviderScope(
    overrides: [
      menuProvider.overrideWith((ref) => Stream.fromIterable(stream)),
      kitchenProvider.overrideWith(
        (ref) => Stream.value(const KitchenState(Kitchen(name: 'Asha', tagline: '', isOpen: true, closedMessage: ''))),
      ),
    ],
    child: const MaterialApp(home: Scaffold(body: MenuPage())),
  );

  final sample = MenuState(
    Menu(
      categories: [Category.fromRow(cat('c1', 'Thali', 1)), Category.fromRow(cat('c2', 'Snacks', 2))],
      dishes: [
        Dish.fromRow(dishRow('1', 'c1', 'Veg Thali', special: true)),
        Dish.fromRow(dishRow('2', 'c1', 'Chicken Thali', veg: false, soldOut: true)),
        Dish.fromRow(dishRow('3', 'c2', 'Samosa')),
      ],
    ),
  );

  testWidgets('shows specials, categories and a sold-out label', (tester) async {
    sizePhone(tester);
    await tester.pumpWidget(wrap([sample]));
    await tester.pumpAndSettle();
    expect(find.text("Today's specials"), findsOneWidget);
    // Each category shows as a filter chip and as a section heading.
    expect(find.text('Thali'), findsWidgets);
    expect(find.text('Snacks'), findsWidgets);
    expect(find.text('Sold out'), findsOneWidget);
    // Veg Thali appears once under its category and once under specials.
    expect(find.text('Veg Thali'), findsNWidgets(2));
  });

  testWidgets('the menu switches between all, veg and non-veg', (tester) async {
    sizePhone(tester);
    await tester.pumpWidget(wrap([sample]));
    await tester.pumpAndSettle();
    expect(find.text('Chicken Thali'), findsOneWidget);
    await tester.tap(find.text('Veg'));
    await tester.pumpAndSettle();
    expect(find.text('Chicken Thali'), findsNothing);
    expect(find.text('Samosa'), findsOneWidget);
    await tester.tap(find.text('Non-veg'));
    await tester.pumpAndSettle();
    expect(find.text('Chicken Thali'), findsOneWidget);
    expect(find.text('Samosa'), findsNothing);
    expect(find.text('Snacks'), findsNothing, reason: 'a category with nothing to show is left out');
    await tester.tap(find.text('All').first);
    await tester.pumpAndSettle();
    expect(find.text('Samosa'), findsOneWidget);
  });

  testWidgets('every dish row has the same height', (tester) async {
    sizePhone(tester, width: 360);
    final menu = Menu(
      categories: [Category.fromRow(cat('c1', 'Biryani', 1))],
      dishes: [
        Dish.fromRow(dishRow('1', 'c1', 'Puri')),
        Dish.fromRow(dishRow('2', 'c1', 'Raita', desc: 'Cool curd')),
        Dish.fromRow(dishRow('3', 'c1', 'Hyderabadi Chicken Biryani Family Pack', desc: 'Rice ' * 30, veg: false)),
        Dish.fromRow(dishRow('4', 'c1', 'Kulfi', desc: 'Milk ' * 30, soldOut: true)),
      ],
    );
    await tester.pumpWidget(wrap([MenuState(menu)]));
    await tester.pumpAndSettle();
    final heights = {for (final e in find.byType(DishRow).evaluate()) e.size!.height.round()};
    expect(find.byType(DishRow), findsNWidgets(4));
    expect(heights, hasLength(1), reason: '$heights');
  });

  testWidgets('searching narrows to matching dishes', (tester) async {
    sizePhone(tester);
    await tester.pumpWidget(wrap([sample]));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchBar), 'samosa');
    await tester.pumpAndSettle();
    expect(find.text('Samosa'), findsOneWidget);
    expect(find.text('Veg Thali'), findsNothing);
    expect(find.text("Today's specials"), findsNothing);
  });

  testWidgets('an offline menu shows the saved-copy banner', (tester) async {
    sizePhone(tester);
    await tester.pumpWidget(wrap([MenuState(sample.menu, offline: true)]));
    await tester.pumpAndSettle();
    expect(find.textContaining('saved menu'), findsOneWidget);
    expect(find.text('Samosa'), findsOneWidget);
  });

  testWidgets('the menu lays out without overflow on a narrow 320px screen', (tester) async {
    sizePhone(tester, width: 320);
    await tester.pumpWidget(wrap([sample]));
    await tester.pumpAndSettle();
    // Any RenderFlex overflow throws and fails the test; reaching here means none.
    expect(find.text('Veg Thali'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
