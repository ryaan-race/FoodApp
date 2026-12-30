import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';

class Kitchen {
  const Kitchen({
    required this.name,
    required this.tagline,
    required this.isOpen,
    required this.closedMessage,
    this.minOrderPaise = 0,
    this.deliveryFeePaise = 0,
    this.freeDeliveryAbovePaise,
    this.offersDelivery = true,
    this.offersPickup = true,
    this.upiId,
    this.phone,
    this.address = '',
    this.hours = '',
    this.logoPath,
  });

  factory Kitchen.fromRow(Map<String, dynamic> row) => Kitchen(
    name: row['name'] as String,
    tagline: row['tagline'] as String,
    isOpen: row['is_open'] as bool,
    closedMessage: row['closed_message'] as String,
    minOrderPaise: (row['min_order_paise'] as num?)?.toInt() ?? 0,
    deliveryFeePaise: (row['delivery_fee_paise'] as num?)?.toInt() ?? 0,
    freeDeliveryAbovePaise: (row['free_delivery_above_paise'] as num?)?.toInt(),
    offersDelivery: row['offers_delivery'] as bool? ?? true,
    offersPickup: row['offers_pickup'] as bool? ?? true,
    upiId: row['upi_id'] as String?,
    phone: row['phone'] as String?,
    address: row['address'] as String? ?? '',
    hours: row['hours_text'] as String? ?? '',
    logoPath: row['logo_path'] as String?,
  );

  final String name;
  final String tagline;
  final bool isOpen;
  final String closedMessage;
  final int minOrderPaise;
  final int deliveryFeePaise;
  final int? freeDeliveryAbovePaise;
  final bool offersDelivery;
  final bool offersPickup;
  final String? upiId;
  final String? phone;
  final String address;
  final String hours;
  final String? logoPath;

  /// The delivery fee for an order of [itemsPaise], after any free-delivery rule.
  int deliveryFeeFor(int itemsPaise) {
    final free = freeDeliveryAbovePaise;
    if (free != null && itemsPaise >= free) return 0;
    return deliveryFeePaise;
  }
}

/// What the app knows about the kitchen right now.
class KitchenState {
  const KitchenState(this.kitchen, {this.offline = false});

  /// Null until the details have been loaded once on this phone.
  final Kitchen? kitchen;
  final bool offline;
}

/// The saved copy first, then live values for as long as the app is open.
final kitchenProvider = StreamProvider<KitchenState>((ref) async* {
  if (!Config.isConnected) {
    yield const KitchenState(null);
    return;
  }
  yield* watchKitchen(
    prefs: await SharedPreferences.getInstance(),
    connect: () => Supabase.instance.client.from('kitchen_settings').stream(primaryKey: ['id']),
  );
});

const _cacheKey = 'kitchen_settings';

/// Reconnects forever. [connect] ends or fails when the connection is lost,
/// which also happens each time Android puts the app to sleep.
Stream<KitchenState> watchKitchen({
  required SharedPreferences prefs,
  required Stream<List<Map<String, dynamic>>> Function() connect,
  Duration Function(int attempt) retryDelay = _retryDelay,
}) async* {
  Kitchen? latest;
  final cached = prefs.getString(_cacheKey);
  if (cached != null) {
    latest = Kitchen.fromRow(jsonDecode(cached) as Map<String, dynamic>);
    yield KitchenState(latest);
  }

  for (var attempt = 0; ; attempt++) {
    try {
      await for (final rows in connect()) {
        if (rows.isEmpty) continue;
        attempt = 0;
        latest = Kitchen.fromRow(rows.first);
        yield KitchenState(latest);
        await prefs.setString(_cacheKey, jsonEncode(rows.first));
      }
    } on Exception catch (error) {
      debugPrint('Kitchen updates stopped: $error');
    }
    yield KitchenState(latest, offline: true);
    await Future<void>.delayed(retryDelay(attempt));
  }
}

Duration _retryDelay(int attempt) => Duration(seconds: min(30, 1 << min(attempt, 5)));
