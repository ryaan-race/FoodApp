import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'account_page.dart';
import 'cart.dart';
import 'config.dart';
import 'menu_page.dart';
import 'nav.dart';
import 'order_pages.dart';
import 'orders_page.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Config.isConnected) {
    await Supabase.initialize(url: Config.supabaseUrl, publishableKey: Config.supabaseKey);
  }
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Anek Latin'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  runApp(const ProviderScope(child: OrdersApp()));
}

class OrdersApp extends ConsumerWidget {
  const OrdersApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'Deepu Kitchen',
    debugShowCheckedModeBanner: false,
    theme: appTheme(Brightness.light),
    darkTheme: appTheme(Brightness.dark),
    themeMode: ref.watch(themeProvider),
    home: const Shell(),
  );
}

class Shell extends ConsumerWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(tabProvider);
    final count = ref.watch(cartProvider.select((c) => c.count));
    final light = Theme.of(context).brightness == Brightness.light;
    return AnnotatedRegion(
      // No app bar here, so the clock and battery need the right colour.
      value: light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: PageWidth(
            child: IndexedStack(index: tab, children: const [MenuPage(), CartTab(), OrdersPage(), AccountPage()]),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          height: 66,
          onDestinationSelected: (t) => ref.read(tabProvider.notifier).go(t),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.soup_kitchen_outlined),
              selectedIcon: Icon(Icons.soup_kitchen),
              label: 'Menu',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: count > 0,
                backgroundColor: Brand.accent,
                textColor: Brand.onAccent,
                label: Text('$count'),
                child: const Icon(Icons.shopping_bag_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: count > 0,
                backgroundColor: Brand.accent,
                textColor: Brand.onAccent,
                label: Text('$count'),
                child: const Icon(Icons.shopping_bag),
              ),
              label: 'Cart',
            ),
            const NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Orders',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Account',
            ),
          ],
        ),
      ),
    );
  }
}
