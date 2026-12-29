import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'account.dart';
import 'config.dart';
import 'theme.dart';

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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failure)));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.read(accountServiceProvider);
    final customer = ref.watch(customerProvider).value;
    final theme = Theme.of(context);

    if (customer != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 16),
          Center(
            child: CircleAvatar(
              radius: 40,
              backgroundColor: Brand.orangeSoft,
              child: Text(
                (customer.name.isNotEmpty ? customer.name : customer.email).characters.first.toUpperCase(),
                style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Brand.orangeDark),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(customer.name.isEmpty ? 'Your account' : customer.name, style: theme.textTheme.headlineMedium),
          ),
          Center(
            child: Text(customer.email, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          ),
          const SizedBox(height: 28),
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.verified_user_outlined),
                  title: Text('Signed in with Google'),
                  subtitle: Text('Your orders are linked to this account.'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _run(service.signOut, 'Could not sign out fully. Try again.'),
            icon: const Icon(Icons.logout),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              foregroundColor: theme.colorScheme.onSurface,
              side: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
            label: const Text('Sign out'),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 24),
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    gradient: Brand.heroGradient,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(
                        color: Brand.orange.withValues(alpha: 0.35),
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: const Center(child: Text('🍲', style: TextStyle(fontSize: 46))),
                ),
                const SizedBox(height: 22),
                Text('Sign in to order', style: theme.textTheme.headlineMedium, textAlign: TextAlign.center),
                const SizedBox(height: 10),
                Text(
                  'Browse the menu freely. Sign in with Google to place your order and track it live — no new password to remember.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant, height: 1.5),
                ),
                const SizedBox(height: 28),
                _GoogleButton(
                  busy: _busy,
                  enabled: widget.canSignIn,
                  onPressed: () => _run(service.signIn, 'Sign-in did not work. Check your connection and try again.'),
                ),
                if (!widget.canSignIn)
                  const Padding(
                    padding: EdgeInsets.only(top: 14),
                    child: Text('Sign-in is not available in this test version.', textAlign: TextAlign.center),
                  ),
                const SizedBox(height: 24),
                Text(
                  'By continuing you agree to our Terms & Privacy. We only use your name and email to manage your orders.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.busy, required this.enabled, required this.onPressed});

  final bool busy;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: OutlinedButton(
        onPressed: busy || !enabled ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: theme.colorScheme.surface,
          foregroundColor: theme.colorScheme.onSurface,
          side: BorderSide(color: theme.colorScheme.outlineVariant),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: busy
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const _GoogleLogo(),
                  const SizedBox(width: 12),
                  Text(
                    'Continue with Google',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
      ),
    );
  }
}

class _GoogleLogo extends StatelessWidget {
  const _GoogleLogo();
  @override
  Widget build(BuildContext context) => SizedBox(width: 22, height: 22, child: CustomPaint(painter: _GooglePainter()));
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final p = Paint()..style = PaintingStyle.fill;
    // Simplified four-colour "G".
    void arc(Color c, double start, double sweep) {
      p.color = c;
      p.style = PaintingStyle.stroke;
      p.strokeWidth = s * 0.26;
      canvas.drawArc(Rect.fromLTWH(s * 0.13, s * 0.13, s * 0.74, s * 0.74), start, sweep, false, p);
    }

    arc(const Color(0xFFEA4335), 2.3, 1.2); // red top-left
    arc(const Color(0xFFFBBC05), 1.9, 0.9); // yellow left
    arc(const Color(0xFF34A853), 0.5, 1.4); // green bottom
    arc(const Color(0xFF4285F4), -0.5, 1.0); // blue right
    // blue bar into centre
    p.style = PaintingStyle.fill;
    p.color = const Color(0xFF4285F4);
    canvas.drawRect(Rect.fromLTWH(s * 0.5, s * 0.42, s * 0.38, s * 0.16), p);
  }

  @override
  bool shouldRepaint(_GooglePainter old) => false;
}
