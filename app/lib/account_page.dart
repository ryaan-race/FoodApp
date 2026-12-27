import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'account.dart';
import 'config.dart';

class AccountPage extends ConsumerStatefulWidget {
  const AccountPage({super.key, this.canSignIn = Config.isConnected && Config.hasGoogleSignIn});

  final bool canSignIn;

  @override
  ConsumerState<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends ConsumerState<AccountPage> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String failure) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (error, stack) {
      debugPrint('$error\n$stack');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failure)));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.read(accountServiceProvider);
    final customer = ref.watch(customerProvider).value;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (customer != null) ...[
          Text(customer.name.isEmpty ? 'Your account' : customer.name, style: text.headlineMedium),
          Text(customer.email),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: _busy ? null : () => _run(service.signOut, 'Could not sign out fully. Try again.'),
            child: const Text('Sign out'),
          ),
        ] else ...[
          Text('Sign in to order', style: text.headlineMedium),
          const SizedBox(height: 8),
          const Text('Use your Google account. There is no new password to remember.'),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy || !widget.canSignIn
                ? null
                : () => _run(service.signIn, 'Sign-in did not work. Check your connection and try again.'),
            child: Text(_busy ? 'Signing in…' : 'Continue with Google'),
          ),
          if (!widget.canSignIn)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('Sign-in is not available in this test version.'),
            ),
        ],
      ],
    );
  }
}
