import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'account.dart';
import 'cart.dart';
import 'kitchen.dart';
import 'menu_page.dart' show dishPhotoUrl;
import 'money.dart';
import 'nav.dart';
import 'orders.dart';
import 'theme.dart';
import 'widgets.dart';

/// The green bar that floats over the menu when the cart has something in it.
class CartBar extends ConsumerWidget {
  const CartBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    if (cart.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Material(
        color: Brand.green,
        borderRadius: BorderRadius.circular(16),
        elevation: 6,
        shadowColor: Brand.green.withValues(alpha: 0.5),
        child: InkWell(
          onTap: () => ref.read(tabProvider.notifier).go(Tabs.cart),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Text(
                  '${cart.count} ${cart.count == 1 ? 'item' : 'items'} · ₹${rupees(cart.itemsPaise)}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                ),
                const Spacer(),
                const Text(
                  'View Cart',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward, color: Colors.white, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The Cart bottom-nav tab.
class CartTab extends ConsumerWidget {
  const CartTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final kitchen = ref.watch(kitchenProvider).value?.kitchen;
    final theme = Theme.of(context);
    final belowMinimum = kitchen != null && !cart.isEmpty && cart.itemsPaise < kitchen.minOrderPaise;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          child: Text('Your Cart', style: theme.textTheme.headlineMedium),
        ),
        if (!cart.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Text(
              kitchen?.name ?? '',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        Expanded(
          child: cart.isEmpty
              ? _EmptyCart(onBrowse: () => ref.read(tabProvider.notifier).go(Tabs.menu))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    _CartItems(cart: cart),
                    const SizedBox(height: 12),
                    _BillCard(itemsPaise: cart.itemsPaise),
                    if (belowMinimum) ...[
                      const SizedBox(height: 12),
                      _Notice(
                        'The smallest order is ₹${rupees(kitchen.minOrderPaise)}. Add a little more to check out.',
                      ),
                    ],
                  ],
                ),
        ),
        if (!cart.isEmpty)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: FilledButton(
                onPressed: belowMinimum
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutPage())),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('₹${rupees(cart.itemsPaise)}'),
                    const Row(
                      children: [Text('Proceed to checkout'), SizedBox(width: 8), Icon(Icons.arrow_forward, size: 20)],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CartItems extends ConsumerWidget {
  const _CartItems({required this.cart});
  final Cart cart;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(cartProvider.notifier);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(
          children: [
            for (final line in cart.lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    DishThumb(url: dishPhotoUrl(line.dish.photoPath), gradientKey: line.dish.id, size: 48, radius: 10),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              VegMark(isVeg: line.dish.isVeg, size: 13),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  line.dish.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '₹${rupees(line.linePaise)}',
                            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _Stepper(
                      quantity: line.quantity,
                      onRemove: () => notifier.setQuantity(line.dish, line.quantity - 1),
                      onAdd: line.quantity >= 50 ? null : () => notifier.setQuantity(line.dish, line.quantity + 1),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.quantity, required this.onRemove, required this.onAdd});
  final int quantity;
  final VoidCallback onRemove;
  final VoidCallback? onAdd;
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFD6E9DF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onRemove,
            child: const Padding(
              padding: EdgeInsets.all(7),
              child: Icon(Icons.remove, size: 16, color: Brand.greenDark),
            ),
          ),
          SizedBox(
            width: 22,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.greenDark),
            ),
          ),
          InkWell(
            onTap: onAdd,
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: Icon(
                Icons.add,
                size: 16,
                color: onAdd == null ? Theme.of(context).disabledColor : Brand.greenDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BillCard extends StatelessWidget {
  const _BillCard({required this.itemsPaise});
  final int itemsPaise;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _billRow(context, 'Item total', '₹${rupees(itemsPaise)}'),
          const SizedBox(height: 10),
          Text(
            'Delivery & taxes are shown at checkout.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _billRow(BuildContext context, String label, String value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: Theme.of(context).textTheme.titleMedium),
      Text(value, style: Theme.of(context).textTheme.titleMedium),
    ],
  );
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart({required this.onBrowse});
  final VoidCallback onBrowse;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shopping_cart_outlined, size: 56, color: theme.colorScheme.outlineVariant),
            const SizedBox(height: 16),
            Text('Your cart is empty', style: theme.textTheme.titleLarge),
            const SizedBox(height: 6),
            Text('Add some dishes from the menu.', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 20),
            FilledButton(onPressed: onBrowse, child: const Text('Browse the menu')),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Brand.orangeSoft, borderRadius: BorderRadius.circular(12)),
    child: Row(
      children: [
        const Icon(Icons.info_outline, color: Brand.orangeDark, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: Brand.orangeDark, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class CheckoutPage extends ConsumerStatefulWidget {
  const CheckoutPage({super.key});

  @override
  ConsumerState<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends ConsumerState<CheckoutPage> {
  final _form = GlobalKey<FormState>();
  bool _delivery = true;
  String _payment = 'cash';
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _note = TextEditingController();
  bool _placing = false;
  bool _filledFromAccount = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _place(Kitchen kitchen) async {
    if (!_form.currentState!.validate()) return;
    setState(() => _placing = true);
    try {
      final placed = await ref
          .read(orderServiceProvider)
          .place(
            cart: ref.read(cartProvider),
            delivery: _delivery,
            paymentMethod: _payment,
            name: _name.text.trim(),
            phone: _phone.text.trim(),
            address: _delivery ? _address.text.trim() : null,
            note: _note.text.trim(),
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ref.read(tabProvider.notifier).go(Tabs.orders);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Order ${placed.code} placed. Track it under Orders.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_message(error))));
    }
    if (mounted) setState(() => _placing = false);
  }

  String _message(Object error) {
    final text = error.toString();
    final match = RegExp(r'[A-Z][^]*?[.!]').firstMatch(text.replaceFirst(RegExp(r'^[^:]*:\s*'), ''));
    return match?.group(0) ?? 'Could not place the order. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final kitchen = ref.watch(kitchenProvider).value?.kitchen;
    final customer = ref.watch(customerProvider).value;
    final theme = Theme.of(context);

    if (customer == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: const _SignInFirst(),
      );
    }
    if (kitchen == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (!_filledFromAccount) {
      _filledFromAccount = true;
      if (_name.text.isEmpty) _name.text = customer.name;
    }
    if (_delivery && !kitchen.offersDelivery) _delivery = false;
    if (!_delivery && !kitchen.offersPickup) _delivery = true;

    final fee = _delivery ? kitchen.deliveryFeeFor(cart.itemsPaise) : 0;
    final total = cart.itemsPaise + fee;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (kitchen.offersDelivery && kitchen.offersPickup)
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Delivery'), icon: Icon(Icons.pedal_bike)),
                  ButtonSegment(value: false, label: Text('Pickup'), icon: Icon(Icons.storefront)),
                ],
                selected: {_delivery},
                onSelectionChanged: (s) => setState(() => _delivery = s.first),
              ),
            const SizedBox(height: 16),
            _label(theme, 'Your details'),
            const SizedBox(height: 10),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Your name', prefixIcon: Icon(Icons.person_outline)),
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter your name' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phone,
              decoration: const InputDecoration(labelText: 'Phone number', prefixIcon: Icon(Icons.phone_outlined)),
              keyboardType: TextInputType.phone,
              validator: (v) => RegExp(r'^\+?[0-9]{10,15}$').hasMatch((v ?? '').replaceAll(RegExp(r'[\s-]'), ''))
                  ? null
                  : 'Enter a 10-digit phone number',
            ),
            if (_delivery) ...[
              const SizedBox(height: 14),
              TextFormField(
                controller: _address,
                decoration: const InputDecoration(
                  labelText: 'Delivery address',
                  prefixIcon: Icon(Icons.location_on_outlined),
                  alignLabelWithHint: true,
                ),
                minLines: 2,
                maxLines: 3,
                validator: (v) => (_delivery && (v == null || v.trim().isEmpty)) ? 'Please enter the address' : null,
              ),
            ],
            const SizedBox(height: 14),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Note for the kitchen (optional)',
                prefixIcon: Icon(Icons.sticky_note_2_outlined),
              ),
              maxLength: 300,
            ),
            const SizedBox(height: 4),
            _label(theme, 'Payment'),
            const SizedBox(height: 8),
            _PaymentOptions(
              payment: _payment,
              delivery: _delivery,
              upiId: kitchen.upiId,
              onChanged: (v) => setState(() => _payment = v),
            ),
            const SizedBox(height: 8),
            _BillSummary(itemsPaise: cart.itemsPaise, feePaise: fee, delivery: _delivery, totalPaise: total),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: Brand.orange),
            onPressed: _placing || cart.isEmpty ? null : () => _place(kitchen),
            child: Text(_placing ? 'Placing…' : 'Place order · ₹${rupees(total)}'),
          ),
        ),
      ),
    );
  }

  Widget _label(ThemeData theme, String text) => Text(text, style: theme.textTheme.titleMedium);
}

class _PaymentOptions extends StatelessWidget {
  const _PaymentOptions({required this.payment, required this.delivery, required this.upiId, required this.onChanged});
  final String payment;
  final bool delivery;
  final String? upiId;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _tile(context, 'cash', Icons.payments_outlined, delivery ? 'Cash on delivery' : 'Cash on pickup'),
        ),
        if (upiId != null) ...[
          const SizedBox(width: 10),
          Expanded(child: _tile(context, 'upi', Icons.qr_code_2, 'UPI')),
        ],
      ],
    );
  }

  Widget _tile(BuildContext context, String value, IconData icon, String label) {
    final on = payment == value;
    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: on ? Brand.greenSoft : null,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: on ? Brand.green : Theme.of(context).colorScheme.outlineVariant,
            width: on ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: on ? Brand.greenDark : Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: on ? Brand.greenDark : Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillSummary extends StatelessWidget {
  const _BillSummary({
    required this.itemsPaise,
    required this.feePaise,
    required this.delivery,
    required this.totalPaise,
  });
  final int itemsPaise;
  final int feePaise;
  final bool delivery;
  final int totalPaise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _row(theme, 'Items', '₹${rupees(itemsPaise)}'),
          if (delivery) ...[
            const SizedBox(height: 10),
            _row(theme, feePaise == 0 ? 'Delivery (free)' : 'Delivery', '₹${rupees(feePaise)}'),
          ],
          const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: DashedDivider()),
          _row(theme, 'To pay', '₹${rupees(totalPaise)}', strong: true),
        ],
      ),
    );
  }

  Widget _row(ThemeData theme, String label, String value, {bool strong = false}) {
    final style = strong
        ? theme.textTheme.titleLarge
        : theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style),
        Text(value, style: strong ? theme.textTheme.titleLarge : theme.textTheme.bodyLarge),
      ],
    );
  }
}

class DashedDivider extends StatelessWidget {
  const DashedDivider({super.key});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final count = (c.maxWidth / 8).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) =>
                SizedBox(width: 4, height: 1, child: ColoredBox(color: Theme.of(context).colorScheme.outlineVariant)),
          ),
        );
      },
    );
  }
}

class _SignInFirst extends ConsumerWidget {
  const _SignInFirst();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 48, color: Brand.orange),
            const SizedBox(height: 16),
            Text(
              'Sign in to place your order',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'You can browse the menu freely. Signing in lets you order and track it.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop();
                ref.read(tabProvider.notifier).go(Tabs.account);
              },
              child: const Text('Go to sign in'),
            ),
          ],
        ),
      ),
    );
  }
}
