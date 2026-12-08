import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';

import '../core/constants/stock_catalog.dart';
import '../core/utils/money_utils.dart';
import '../models/holding.dart';
import '../models/order.dart';
import '../services/market_feed_service.dart';
import '../services/storage_service.dart';

/// Default starting cash balance for the simulated trading wallet.
final Decimal kInitialWalletBalance = Decimal.parse('1000000.00');

/// Result of validating an order before submission.
class OrderValidation {
  const OrderValidation._({
    required this.isValid,
    this.quantity,
    this.projectedValue,
    this.errorMessage,
  });

  const OrderValidation.valid({
    required int quantity,
    required Decimal projectedValue,
  }) : this._(
         isValid: true,
         quantity: quantity,
         projectedValue: projectedValue,
       );

  const OrderValidation.invalid(
    String message, {
    int? quantity,
    Decimal? projectedValue,
  }) : this._(
         isValid: false,
         quantity: quantity,
         projectedValue: projectedValue,
         errorMessage: message,
       );

  final bool isValid;
  final int? quantity;
  final Decimal? projectedValue;
  final String? errorMessage;
}

/// Result of submitting an order.
class OrderExecutionResult {
  const OrderExecutionResult._({
    required this.success,
    this.order,
    this.errorMessage,
  });

  const OrderExecutionResult.success(TradeOrder order)
    : this._(success: true, order: order);

  const OrderExecutionResult.failure(String message)
    : this._(success: false, errorMessage: message);

  final bool success;
  final TradeOrder? order;
  final String? errorMessage;
}

/// Manages wallet balance, stock holdings, and order history with persistence.
class PortfolioController extends ChangeNotifier {
  PortfolioController({
    required StorageService storage,
    required MarketFeedService marketFeed,
  }) : _storage = storage,
       _marketFeed = marketFeed {
    _loadInitial();
  }

  final StorageService _storage;
  final MarketFeedService _marketFeed;

  late Decimal _walletBalance;
  final Map<String, Holding> _holdings = {};
  final List<TradeOrder> _orders = [];

  Decimal get walletBalance => _walletBalance;
  List<Holding> get holdings => List.unmodifiable(_holdings.values);
  List<TradeOrder> get orders => List.unmodifiable(_orders);

  Holding? holdingFor(String symbol) => _holdings[symbol];
  int heldQuantity(String symbol) => _holdings[symbol]?.quantity ?? 0;

  void _loadInitial() {
    _walletBalance = _storage.loadWalletBalance() ?? kInitialWalletBalance;
    for (final holding in _storage.loadHoldings()) {
      if (StockCatalog.bySymbol.containsKey(holding.symbol) &&
          holding.quantity > 0) {
        _holdings[holding.symbol] = holding;
      }
    }
    _orders.addAll(_storage.loadOrders());
  }

  /// Validates order inputs against live [currentLtp], wallet balance, and holdings.
  OrderValidation validateOrder({
    required String symbol,
    required OrderSide side,
    required String rawQuantity,
    required Decimal currentLtp,
  }) {
    final trimmed = rawQuantity.trim();
    if (trimmed.isEmpty) {
      return const OrderValidation.invalid('Enter a quantity');
    }

    final parsedInt = int.tryParse(trimmed);
    if (parsedInt == null) {
      final maybeDecimal = Decimal.tryParse(trimmed);
      if (maybeDecimal != null) {
        return const OrderValidation.invalid(
          'Quantity must be a whole number (no fractions)',
        );
      }
      return const OrderValidation.invalid('Enter a valid whole number');
    }

    if (parsedInt <= 0) {
      return const OrderValidation.invalid(
        'Quantity must be greater than zero',
      );
    }

    final orderValue = MoneyUtils.round(
      currentLtp * Decimal.fromInt(parsedInt),
      scale: 2,
    );

    if (side == OrderSide.buy) {
      if (orderValue > _walletBalance) {
        return OrderValidation.invalid(
          'Insufficient balance: need ${MoneyUtils.formatInr(orderValue)}, '
          'available ${MoneyUtils.formatInr(_walletBalance)}',
          quantity: parsedInt,
          projectedValue: orderValue,
        );
      }
    } else {
      final held = heldQuantity(symbol);
      if (held <= 0) {
        return OrderValidation.invalid(
          'You do not hold any shares of $symbol',
          quantity: parsedInt,
          projectedValue: orderValue,
        );
      }
      if (parsedInt > held) {
        return OrderValidation.invalid(
          'Insufficient holdings: requested $parsedInt, you hold $held',
          quantity: parsedInt,
          projectedValue: orderValue,
        );
      }
    }

    return OrderValidation.valid(
      quantity: parsedInt,
      projectedValue: orderValue,
    );
  }

  /// Executes a market order at the current LTP at the exact moment of submission.
  OrderExecutionResult placeOrder({
    required String symbol,
    required OrderSide side,
    required String rawQuantity,
  }) {
    if (!StockCatalog.bySymbol.containsKey(symbol)) {
      return OrderExecutionResult.failure('Unknown symbol: $symbol');
    }

    final executionLtp = _marketFeed.currentQuote(symbol).ltp;
    final validation = validateOrder(
      symbol: symbol,
      side: side,
      rawQuantity: rawQuantity,
      currentLtp: executionLtp,
    );

    if (!validation.isValid ||
        validation.quantity == null ||
        validation.projectedValue == null) {
      return OrderExecutionResult.failure(
        validation.errorMessage ?? 'Invalid order',
      );
    }

    final qty = validation.quantity!;
    final orderValue = validation.projectedValue!;

    if (side == OrderSide.buy) {
      _walletBalance = _walletBalance - orderValue;
      final existing = _holdings[symbol];
      if (existing == null) {
        _holdings[symbol] = Holding(
          symbol: symbol,
          quantity: qty,
          totalInvested: orderValue,
        );
      } else {
        _holdings[symbol] = Holding(
          symbol: symbol,
          quantity: existing.quantity + qty,
          totalInvested: existing.totalInvested + orderValue,
        );
      }
    } else {
      final existing = _holdings[symbol]!;
      _walletBalance = _walletBalance + orderValue;
      final remainingQty = existing.quantity - qty;
      if (remainingQty <= 0) {
        _holdings.remove(symbol);
      } else {
        final remainingInvested = MoneyUtils.rationalToDecimal(
          (existing.totalInvested * Decimal.fromInt(remainingQty)) /
              Decimal.fromInt(existing.quantity),
          scale: 2,
        );
        _holdings[symbol] = Holding(
          symbol: symbol,
          quantity: remainingQty,
          totalInvested: remainingInvested,
        );
      }
    }

    final now = DateTime.now();
    final order = TradeOrder(
      id: 'ORD-${now.microsecondsSinceEpoch}',
      symbol: symbol,
      side: side,
      quantity: qty,
      executionPrice: executionLtp,
      totalValue: orderValue,
      timestamp: now,
    );
    _orders.insert(0, order);

    notifyListeners();
    _persistAll();

    return OrderExecutionResult.success(order);
  }

  /// Resets wallet, holdings, and order history back to initial demo defaults.
  void resetAccount() {
    _walletBalance = kInitialWalletBalance;
    _holdings.clear();
    _orders.clear();
    notifyListeners();
    _persistAll();
  }

  void _persistAll() {
    unawaited(_storage.saveWalletBalance(_walletBalance));
    unawaited(_storage.saveHoldings(_holdings.values.toList()));
    unawaited(_storage.saveOrders(_orders));
  }
}
