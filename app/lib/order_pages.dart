import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'account.dart';
import 'cart.dart';
import 'kitchen.dart';
import 'money.dart';
import 'orders.dart';

/// A bar that floats over the menu when the cart has something in it.
class CartBar extends ConsumerWidget {
  const CartBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    if (cart.isEmpty) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FilledButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartPage())),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          child: Row(
            children: [
              Text('${cart.count} ${cart.count == 1 ? 'item' : 'items'}'),
              const Spacer(),
              Text(
                'View cart · ₹${rupees(cart.itemsPaise)}',
                style: TextStyle(color: colors.onPrimary, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward),
            ],
          ),
        ),
      ),
    );
  }
}

class CartPage extends ConsumerWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final notifier = ref.read(cartProvider.notifier);
    final kitchen = ref.watch(kitchenProvider).value?.kitchen;
    final theme = Theme.of(context);

    final belowMinimum = kitchen != null && cart.itemsPaise < kitchen.minOrderPaise;

    return Scaffold(
      appBar: AppBar(title: const Text('Your cart')),
      body: cart.isEmpty
          ? const Center(
              child: Padding(padding: EdgeInsets.all(32), child: Text('Your cart is empty.')),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final line in cart.lines)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(line.dish.name, style: theme.textTheme.titleMedium),
                                Text('₹${rupees(line.dish.pricePaise)} each', style: theme.textTheme.bodySmall),
                              ],
                            ),
                          ),
                          IconButton.filledTonal(
                            onPressed: () => notifier.setQuantity(line.dish, line.quantity - 1),
                            icon: const Icon(Icons.remove),
                            visualDensity: VisualDensity.compact,
                          ),
                          SizedBox(
                            width: 28,
                            child: Text(
                              '${line.quantity}',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          IconButton.filledTonal(
                            onPressed: line.quantity >= 50
                                ? null
                                : () => notifier.setQuantity(line.dish, line.quantity + 1),
                            icon: const Icon(Icons.add),
                            visualDensity: VisualDensity.compact,
                          ),
                          SizedBox(
                            width: 72,
                            child: Text(
                              '₹${rupees(line.linePaise)}',
                              textAlign: TextAlign.end,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                if (belowMinimum)
                  Card(
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: Text('The smallest order is ₹${rupees(kitchen.minOrderPaise)}. Add a little more.'),
                    ),
                  ),
              ],
            ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: belowMinimum
                      ? null
                      : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutPage())),
                  child: Text('Go to checkout · ₹${rupees(cart.itemsPaise)}'),
                ),
              ),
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
      Navigator.of(context).popUntil((route) => route.isFirst);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Order ${placed.code} placed. Track it under Orders.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_message(error))));
      }
    }
    if (mounted) setState(() => _placing = false);
  }

  /// The kitchen's own words when it refuses, else a general message.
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
    if (!_filledFromAccount) {
      _filledFromAccount = true;
      if (_name.text.isEmpty) _name.text = customer.name;
    }
    // Keep the fulfilment choice to one the kitchen offers.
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
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Your name', border: OutlineInputBorder()),
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter your name' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phone,
              decoration: const InputDecoration(labelText: 'Phone number', border: OutlineInputBorder()),
              keyboardType: TextInputType.phone,
              validator: (v) => RegExp(r'^\+?[0-9]{10,15}$').hasMatch((v ?? '').replaceAll(RegExp(r'[\s-]'), ''))
                  ? null
                  : 'Enter a 10-digit phone number',
            ),
            if (_delivery) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _address,
                decoration: const InputDecoration(labelText: 'Delivery address', border: OutlineInputBorder()),
                minLines: 2,
                maxLines: 3,
                validator: (v) => (_delivery && (v == null || v.trim().isEmpty)) ? 'Please enter the address' : null,
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Note for the kitchen (optional)',
                border: OutlineInputBorder(),
              ),
              maxLength: 300,
            ),
            Text('Payment', style: Theme.of(context).textTheme.titleMedium),
            RadioGroup<String>(
              groupValue: _payment,
              onChanged: (v) => setState(() => _payment = v!),
              child: Column(
                children: [
                  RadioListTile(value: 'cash', title: Text(_delivery ? 'Cash on delivery' : 'Cash on pickup')),
                  if (kitchen.upiId != null) RadioListTile(value: 'upi', title: Text('UPI to ${kitchen.upiId}')),
                ],
              ),
            ),
            const Divider(height: 32),
            _Line('Items', cart.itemsPaise),
            if (_delivery) _Line(fee == 0 ? 'Delivery (free)' : 'Delivery', fee),
            _Line('Total', total, strong: true),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _placing || cart.isEmpty ? null : () => _place(kitchen),
            child: Text(_placing ? 'Placing…' : 'Place order · ₹${rupees(total)}'),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.paise, {this.strong = false});

  final String label;
  final int paise;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong ? Theme.of(context).textTheme.titleLarge : Theme.of(context).textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text('₹${rupees(paise)}', style: style),
        ],
      ),
    );
  }
}

class _SignInFirst extends StatelessWidget {
  const _SignInFirst();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(32),
      child: Center(
        child: Text('Please sign in on the Account tab before placing an order.', textAlign: TextAlign.center),
      ),
    );
  }
}
