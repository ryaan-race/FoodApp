import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/account.dart';
import 'package:orders/account_page.dart';
import 'package:orders/home_page.dart';
import 'package:orders/kitchen.dart';
import 'package:orders/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const open = Kitchen(name: 'Asha Kitchen', tagline: 'Fresh thali', isOpen: true, closedMessage: 'Back at 6');
const closed = Kitchen(name: 'Asha Kitchen', tagline: 'Fresh thali', isOpen: false, closedMessage: 'Back at 6');

class FakeAccount extends AccountService {
  FakeAccount(this.onSignIn);

  final Future<bool> Function() onSignIn;

  @override
  Future<bool> signIn() => onSignIn();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a build without a database says it is a test version', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: OrdersApp()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Test version'), findsWidgets);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Sign-in is not available in this test version.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
  });

  testWidgets('home follows live changes and keeps details when offline', (tester) async {
    final live = StreamController<KitchenState>();
    addTearDown(live.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [kitchenProvider.overrideWith((ref) => live.stream)],
        child: const MaterialApp(home: Scaffold(body: HomePage())),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    live.add(const KitchenState(closed));
    await tester.pumpAndSettle();
    expect(find.text('Closed now'), findsOneWidget);
    expect(find.text('Back at 6'), findsOneWidget);

    live.add(const KitchenState(open));
    await tester.pumpAndSettle();
    expect(find.text('Open now'), findsOneWidget);
    expect(find.text('Back at 6'), findsNothing);

    live.add(const KitchenState(open, offline: true));
    await tester.pumpAndSettle();
    expect(find.textContaining('You are offline'), findsOneWidget);
    expect(find.text('Asha Kitchen'), findsOneWidget);
  });

  test('starts from the saved copy and reconnects after the connection drops', () async {
    Map<String, dynamic> row(bool isOpen) => {'name': 'Asha', 'tagline': '', 'is_open': isOpen, 'closed_message': ''};
    SharedPreferences.setMockInitialValues({'kitchen_settings': jsonEncode(row(false))});
    final prefs = await SharedPreferences.getInstance();
    final connections = [
      Stream<List<Map<String, dynamic>>>.error(Exception('no network')),
      Stream.value([row(true)]), // Connects, then closes.
      Stream.value([row(false)]),
    ].iterator;

    final states = await watchKitchen(
      prefs: prefs,
      connect: () => (connections..moveNext()).current,
      retryDelay: (_) => Duration.zero,
    ).take(5).toList();

    expect(
      [for (final state in states) (state.kitchen!.isOpen, state.offline)],
      [(false, false), (false, true), (true, false), (true, true), (false, false)],
    );
    expect(jsonDecode(prefs.getString('kitchen_settings')!), row(true));
  });

  testWidgets('sign-in failure is explained and the button works again', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerProvider.overrideWith((ref) => Stream.value(null)),
          accountServiceProvider.overrideWithValue(FakeAccount(() async => throw Exception('no network'))),
        ],
        child: const MaterialApp(home: Scaffold(body: AccountPage(canSignIn: true))),
      ),
    );
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Sign-in did not work'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
  });

  testWidgets('a signed-in customer sees their account', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerProvider.overrideWith((ref) => Stream.value(const Customer(name: 'Asha', email: 'asha@example.com'))),
        ],
        child: const MaterialApp(home: Scaffold(body: AccountPage(canSignIn: true))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
  });
}
