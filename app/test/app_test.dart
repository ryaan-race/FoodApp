import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/account.dart';
import 'package:orders/account_page.dart';
import 'package:orders/kitchen.dart';
import 'package:orders/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAccount extends AccountService {
  FakeAccount(this.onSignIn);

  final Future<bool> Function() onSignIn;

  @override
  Future<bool> signIn() => onSignIn();
}

OutlinedButton googleButton(WidgetTester tester) =>
    tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Continue with Google'));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a build without a database says it is a test version', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: OrdersApp()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Test version'), findsWidgets);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Sign-in is not available in this test version.'), findsOneWidget);
    expect(googleButton(tester).onPressed, isNull);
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
    expect(googleButton(tester).onPressed, isNotNull);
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
