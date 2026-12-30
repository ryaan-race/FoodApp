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

/// The bar that floats over the menu when the cart has something in it.
class CartBar extends ConsumerWidget {
  const CartBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    if (cart.isEmpty) return const SizedBox.shrink();
    const text = TextStyle(color: Brand.onAccent, fontWeight: FontWeight.w700, fontSize: 17);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Material(
        color: Brand.accent,
        borderRadius: BorderRadius.circular(14),
        elevation: 6,
        child: InkWell(
          onTap: () => ref.read(tabProvider.notifier).go(Tabs.cart),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${cart.count} ${cart.count == 1 ? 'item' : 'items'}, ₹${rupees(cart.itemsPaise)}',
                    style: text,
                  ),
                ),
                const Text('View cart', style: text),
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
    if (cart.isEmpty) {
      return EmptyNote(
        'Your cart is empty.',
        icon: Icons.shopping_bag_outlined,
        action: FilledButton(
          onPressed: () => ref.read(tabProvider.notifier).go(Tabs.menu),
          child: const Text('See the menu'),
        ),
      );
    }
    final belowMinimum = kitchen != null && cart.itemsPaise < kitchen.minOrderPaise;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              _CartSlip(cart: cart),
              if (belowMinimum) ...[
                const SizedBox(height: 14),
                Notice('The smallest order is ₹${rupees(kitchen.minOrderPaise)}. Add a little more to check out.'),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: FilledButton(
            onPressed: belowMinimum
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutPage())),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
            child: const Text('Continue'),
          ),
        ),
      ],
    );
  }
}

class _CartSlip extends ConsumerWidget {
  const _CartSlip({required this.cart});

  final Cart cart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(cartProvider.notifier);
    return PaperSlip(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Your order', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final line in cart.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  DishImage(
                    name: line.dish.name,
                    isVeg: line.dish.isVeg,
                    url: dishPhotoUrl(line.dish.photoPath),
                    size: 40,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          line.dish.name,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5, height: 1.15),
                        ),
                        Text('₹${rupees(line.linePaise)}', style: const TextStyle(color: Brand.onPaperMuted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AddButton(
                    name: line.dish.name,
                    quantity: line.quantity,
                    onChanged: (q) => notifier.setQuantity(line.dish, q),
                  ),
                ],
              ),
            ),
          const DashedLine(),
          SlipRow('Food', '₹${rupees(cart.itemsPaise)}', strong: true),
          const Text('Delivery is added on the next page.', style: TextStyle(color: Brand.onPaperMuted)),
        ],
      ),
    );
  }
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
  bool _filledFromOrder = false;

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
            // The kitchen's records keep digits only.
            phone: _phone.text.replaceAll(RegExp(r'[\s-]'), ''),
            address: _delivery ? _address.text.trim() : null,
            note: _note.text.trim(),
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ref.read(tabProvider.notifier).go(Tabs.orders);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Order ${placed.code} placed.')));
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
    if (_name.text.isEmpty && !_filledFromAccount) _name.text = customer.name;
    _filledFromAccount = true;
    // Start from the last order, once it has loaded, without touching typed text.
    final past = ref.watch(ordersProvider).value;
    if (past != null && past.isNotEmpty && !_filledFromOrder) {
      _filledFromOrder = true;
      if (_name.text.isEmpty) _name.text = past.first.customerName;
      if (_phone.text.isEmpty) _phone.text = past.first.customerPhone;
      final address = past.map((o) => o.address ?? '').where((a) => a.isNotEmpty).firstOrNull;
      if (_address.text.isEmpty && address != null) _address.text = address;
    }
    if (_delivery && !kitchen.offersDelivery) _delivery = false;
    if (!_delivery && !kitchen.offersPickup) _delivery = true;

    final fee = _delivery ? kitchen.deliveryFeeFor(cart.itemsPaise) : 0;
    final total = cart.itemsPaise + fee;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: PageWidth(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              if (kitchen.offersDelivery && kitchen.offersPickup)
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, label: Text('Delivery')),
                    ButtonSegment(value: false, label: Text('Pickup')),
                  ],
                  selected: {_delivery},
                  onSelectionChanged: (s) => setState(() => _delivery = s.first),
                ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Your name'),
                textCapitalization: TextCapitalization.words,
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter your name' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                decoration: const InputDecoration(labelText: 'Phone number'),
                keyboardType: TextInputType.phone,
                validator: (v) => RegExp(r'^\+?[0-9]{10,15}$').hasMatch((v ?? '').replaceAll(RegExp(r'[\s-]'), ''))
                    ? null
                    : 'Enter a 10-digit phone number',
              ),
              if (_delivery) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _address,
                  decoration: const InputDecoration(labelText: 'Delivery address', alignLabelWithHint: true),
                  minLines: 2,
                  maxLines: 3,
                  validator: (v) => (_delivery && (v == null || v.trim().isEmpty)) ? 'Please enter the address' : null,
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _note,
                decoration: const InputDecoration(labelText: 'Note for the kitchen (optional)'),
                maxLength: 300,
              ),
              const SizedBox(height: 4),
              if (kitchen.upiId == null)
                Text(_delivery ? 'Pay in cash when it arrives.' : 'Pay in cash when you collect it.')
              else
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'cash', label: Text('Cash')),
                    ButtonSegment(value: 'upi', label: Text('UPI')),
                  ],
                  selected: {_payment},
                  onSelectionChanged: (s) => setState(() => _payment = s.first),
                ),
              const SizedBox(height: 20),
              PaperSlip(
                child: Column(
                  children: [
                    SlipRow('Food', '₹${rupees(cart.itemsPaise)}'),
                    if (_delivery) SlipRow('Delivery', fee == 0 ? 'Free' : '₹${rupees(fee)}'),
                    const DashedLine(),
                    SlipRow('To pay', '₹${rupees(total)}', strong: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: PageWidth(
          height: 1,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
              onPressed: _placing || cart.isEmpty ? null : () => _place(kitchen),
              child: Text(_placing ? 'Placing…' : 'Place order, ₹${rupees(total)}'),
            ),
          ),
        ),
      ),
    );
  }
}

class _SignInFirst extends ConsumerWidget {
  const _SignInFirst();

  @override
  Widget build(BuildContext context, WidgetRef ref) => EmptyNote(
    'Sign in to place your order. You can then follow it here.',
    icon: Icons.lock_outline,
    action: FilledButton(
      onPressed: () {
        Navigator.of(context).pop();
        ref.read(tabProvider.notifier).go(Tabs.account);
      },
      child: const Text('Sign in'),
    ),
  );
}
