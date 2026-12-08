import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/holding.dart';
import '../models/order.dart';
import '../models/watchlist.dart';

/// Persists watchlists, wallet balance, holdings, and orders locally.
class StorageService {
  StorageService(this._prefs);

  static const _watchlistsKey = 'trading_app_watchlists_v1';
  static const _activeWatchlistKey = 'trading_app_active_watchlist_v1';
  static const _walletBalanceKey = 'trading_app_wallet_balance_v1';
  static const _holdingsKey = 'trading_app_holdings_v1';
  static const _ordersKey = 'trading_app_orders_v1';

  final SharedPreferences _prefs;

  static Future<StorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  /// Returns `null` when watchlists have never been saved (first launch).
  List<Watchlist>? loadWatchlists() {
    final raw = _prefs.getString(_watchlistsKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Watchlist.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveWatchlists(List<Watchlist> watchlists) async {
    final encoded = jsonEncode(watchlists.map((w) => w.toJson()).toList());
    await _prefs.setString(_watchlistsKey, encoded);
  }

  String? loadActiveWatchlistId() => _prefs.getString(_activeWatchlistKey);

  Future<void> saveActiveWatchlistId(String? id) async {
    if (id == null) {
      await _prefs.remove(_activeWatchlistKey);
    } else {
      await _prefs.setString(_activeWatchlistKey, id);
    }
  }

  Decimal? loadWalletBalance() {
    final raw = _prefs.getString(_walletBalanceKey);
    if (raw == null) return null;
    return Decimal.tryParse(raw);
  }

  Future<void> saveWalletBalance(Decimal balance) async {
    await _prefs.setString(_walletBalanceKey, balance.toString());
  }

  List<Holding> loadHoldings() {
    final raw = _prefs.getString(_holdingsKey);
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Holding.fromJson)
          .where((h) => h.quantity > 0)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveHoldings(List<Holding> holdings) async {
    final encoded = jsonEncode(holdings.map((h) => h.toJson()).toList());
    await _prefs.setString(_holdingsKey, encoded);
  }

  List<TradeOrder> loadOrders() {
    final raw = _prefs.getString(_ordersKey);
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(TradeOrder.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveOrders(List<TradeOrder> orders) async {
    final encoded = jsonEncode(orders.map((o) => o.toJson()).toList());
    await _prefs.setString(_ordersKey, encoded);
  }
}
