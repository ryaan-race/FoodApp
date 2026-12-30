import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/cart.dart';
import 'package:orders/config.dart';
import 'package:orders/food_art.dart';
import 'package:orders/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sample.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every drawing is bundled', () {
    final keys = {
      for (final name in [
        ...sampleNames, 'Raita', 'Kheer', 'Idli', 'Fried Rice', 'Kadai Paneer', 'Chilli Special', 'Special Thali', //
        'Caramel Custard', 'Chocolate Brownie', 'Fruit Cake', 'Mutton Shorba', 'Keema Naan', 'Aloo Paratha', 'Puri', //
        'Cold Coffee', 'Sweet Lassi', 'Mango Lassi', 'Fresh Lime Soda', 'Orange Juice', 'Crispy Corn',
      ])
        for (final veg in [true, false]) foodArt(name, isVeg: veg),
    };
    for (final path in keys) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
    expect(foodArtKey('Chicken 65', isVeg: false), 'chicken_65');
    expect(foodArtKey('Paneer Tikka Masala', isVeg: true), 'paneer');
  });

  test('the version shown in the app is the version that is built', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: ${Config.version}+'));
  });

  for (final (width, scale) in [(320.0, 1.0), (320.0, 1.3), (390.0, 1.0), (820.0, 1.0)]) {
    testWidgets('every tab fits at $width wide, text x$scale', (tester) async {
      tester.view.physicalSize = Size(width, 720);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final container = sampleContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const OrdersApp()));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pump();
      final cart = container.read(cartProvider.notifier);
      for (final d in sampleMenu.dishes.take(3)) {
        cart.add(d);
      }
      for (final tab in ['Cart', 'Orders', 'Account', 'Menu']) {
        await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: tab);
      }
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Cart')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Continue'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
      // Filled in from the last order.
      expect(find.text('12 MG Road, 2nd floor'), findsOneWidget);
      expect(find.text('9876543210'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
