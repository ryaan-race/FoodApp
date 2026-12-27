import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';

class Kitchen {
  const Kitchen({required this.name, required this.tagline, required this.isOpen, required this.closedMessage});

  factory Kitchen.fromRow(Map<String, dynamic> row) => Kitchen(
    name: row['name'] as String,
    tagline: row['tagline'] as String,
    isOpen: row['is_open'] as bool,
    closedMessage: row['closed_message'] as String,
  );

  final String name;
  final String tagline;
  final bool isOpen;
  final String closedMessage;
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
