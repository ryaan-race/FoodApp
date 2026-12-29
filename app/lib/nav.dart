import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Index of the selected bottom-nav tab, so widgets inside a page (the cart
/// bar, "sign in to order") can move the shell to another tab.
class TabIndex extends Notifier<int> {
  @override
  int build() => 0;

  void go(int tab) => state = tab;
}

final tabProvider = NotifierProvider<TabIndex, int>(TabIndex.new);

abstract final class Tabs {
  static const menu = 0;
  static const search = 1;
  static const cart = 2;
  static const orders = 3;
  static const account = 4;
}
