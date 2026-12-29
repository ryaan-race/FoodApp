import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import 'account.dart';
import 'config.dart';
import 'theme.dart';

class AccountPage extends ConsumerStatefulWidget {
  const AccountPage({
    super.key,
    this.canSignIn = Config.isConnected && Config.hasGoogleSignIn,
    this.emailEnabled = Config.isConnected,
  });

  /// Whether Google sign-in is available.
  final bool canSignIn;

  /// Whether email + password sign-in is available.
  final bool emailEnabled;

  @override
  ConsumerState<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends ConsumerState<AccountPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _signUp = false;
  bool _showPassword = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() action, String failure) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (error, stack) {
      debugPrint('$error\n$stack');
      if (mounted) _snack(failure);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _submitEmail(AccountService service) async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final password = _password.text;
    if (!email.contains('@') || email.length < 3) return _snack('Enter a valid email address.');
    if (password.length < 6) return _snack('Password must be at least 6 characters.');
    if (_signUp && name.isEmpty) return _snack('Please enter your name.');

    setState(() => _busy = true);
    try {
      if (_signUp) {
        final signedIn = await service.signUpWithEmail(name: name, email: email, password: password);
        if (!signedIn && mounted) {
          setState(() => _signUp = false);
          _snack('Account created. Check your email to confirm, then sign in.');
        }
      } else {
        await service.signInWithEmail(email: email, password: password);
      }
    } on AuthException catch (error) {
      _snack(error.message);
    } catch (error, stack) {
      debugPrint('$error\n$stack');
      _snack('Something went wrong. Please try again.');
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
          const Card(
            child: ListTile(
              leading: Icon(Icons.verified_user_outlined),
              title: Text('You are signed in'),
              subtitle: Text('Your orders are linked to this account.'),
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

    final showGoogle = widget.canSignIn || !widget.emailEnabled;
    final showOr = widget.emailEnabled && widget.canSignIn;

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                Center(
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      gradient: Brand.heroGradient,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Brand.orange.withValues(alpha: 0.35),
                          blurRadius: 22,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: const Center(child: Text('🍲', style: TextStyle(fontSize: 42))),
                  ),
                ),
                const SizedBox(height: 18),
                Text('Sign in to order', style: theme.textTheme.headlineMedium, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  'Browse the menu freely. Sign in or create an account to place your order and track it live.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant, height: 1.5),
                ),
                const SizedBox(height: 24),
                if (widget.emailEnabled) ...[
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Sign in')),
                      ButtonSegment(value: true, label: Text('Create account')),
                    ],
                    selected: {_signUp},
                    onSelectionChanged: _busy ? null : (s) => setState(() => _signUp = s.first),
                    showSelectedIcon: false,
                  ),
                  const SizedBox(height: 18),
                  if (_signUp) ...[
                    TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Your name', prefixIcon: Icon(Icons.person_outline)),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: !_showPassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                        onPressed: () => setState(() => _showPassword = !_showPassword),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _busy ? null : () => _submitEmail(service),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    child: _busy
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : Text(_signUp ? 'Create account' : 'Sign in'),
                  ),
                ],
                if (showOr)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Row(
                      children: [
                        Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text('or', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                        ),
                        Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
                      ],
                    ),
                  ),
                if (showGoogle) ...[
                  if (!showOr) const SizedBox(height: 4),
                  _GoogleButton(
                    busy: _busy,
                    enabled: widget.canSignIn,
                    onPressed: () => _run(service.signIn, 'Sign-in did not work. Check your connection and try again.'),
                  ),
                ],
                if (!widget.emailEnabled && !widget.canSignIn)
                  const Padding(
                    padding: EdgeInsets.only(top: 14),
                    child: Text('Sign-in is not available in this test version.', textAlign: TextAlign.center),
                  ),
                const SizedBox(height: 22),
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
