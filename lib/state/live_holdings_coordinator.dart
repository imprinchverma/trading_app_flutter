import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';

import '../core/utils/money_utils.dart';
import '../models/holding.dart';
import '../services/market_feed_service.dart';
import 'portfolio_controller.dart';

/// Sort fields supported on the Holdings screen.
enum HoldingsSortField { pnl, symbol, currentValue }

/// Aggregate portfolio valuation and P&L snapshot.
class PortfolioSummary {
  const PortfolioSummary({
    required this.totalInvested,
    required this.currentValue,
    required this.totalPnl,
    required this.totalPnlPercent,
  });

  static final empty = PortfolioSummary(
    totalInvested: Decimal.zero,
    currentValue: Decimal.zero,
    totalPnl: Decimal.zero,
    totalPnlPercent: Decimal.zero,
  );

  final Decimal totalInvested;
  final Decimal currentValue;
  final Decimal totalPnl;
  final Decimal totalPnlPercent;

  bool get isPositive => totalPnl >= Decimal.zero;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PortfolioSummary &&
            totalInvested == other.totalInvested &&
            currentValue == other.currentValue &&
            totalPnl == other.totalPnl &&
            totalPnlPercent == other.totalPnlPercent;
  }

  @override
  int get hashCode =>
      Object.hash(totalInvested, currentValue, totalPnl, totalPnlPercent);
}

/// Coordinates live portfolio summary aggregation and dynamic P&L sorting
/// without triggering full-list rebuilds on every tick.
class LiveHoldingsCoordinator {
  LiveHoldingsCoordinator({
    required PortfolioController portfolio,
    required MarketFeedService marketFeed,
  }) : _portfolio = portfolio,
       _marketFeed = marketFeed {
    _portfolio.addListener(_onPortfolioChanged);
    _syncQuoteSubscriptions();
    _recompute();
  }

  final PortfolioController _portfolio;
  final MarketFeedService _marketFeed;

  final ValueNotifier<PortfolioSummary> summary =
      ValueNotifier<PortfolioSummary>(PortfolioSummary.empty);
  final ValueNotifier<List<String>> orderedSymbols =
      ValueNotifier<List<String>>(const []);
  final ValueNotifier<HoldingsSortField> sortField =
      ValueNotifier<HoldingsSortField>(HoldingsSortField.pnl);
  final ValueNotifier<bool> sortAscending = ValueNotifier<bool>(false);

  final Map<String, VoidCallback> _quoteListeners = {};

  void setSort(HoldingsSortField field) {
    if (sortField.value == field) {
      sortAscending.value = !sortAscending.value;
    } else {
      sortField.value = field;
      // Default direction: Symbol A-Z ascending; P&L and Current Value descending.
      sortAscending.value = field == HoldingsSortField.symbol;
    }
    _recompute();
  }

  void _onPortfolioChanged() {
    _syncQuoteSubscriptions();
    _recompute();
  }

  void _syncQuoteSubscriptions() {
    final heldSymbols = _portfolio.holdings.map((h) => h.symbol).toSet();

    final toRemove = _quoteListeners.keys
        .where((s) => !heldSymbols.contains(s))
        .toList();
    for (final symbol in toRemove) {
      final listener = _quoteListeners.remove(symbol)!;
      _marketFeed.quoteListenable(symbol).removeListener(listener);
    }

    for (final symbol in heldSymbols) {
      if (!_quoteListeners.containsKey(symbol)) {
        void onQuoteTick() => _recompute();
        _quoteListeners[symbol] = onQuoteTick;
        _marketFeed.quoteListenable(symbol).addListener(onQuoteTick);
      }
    }
  }

  void _recompute() {
    final holdings = _portfolio.holdings;
    if (holdings.isEmpty) {
      summary.value = PortfolioSummary.empty;
      if (orderedSymbols.value.isNotEmpty) {
        orderedSymbols.value = const [];
      }
      return;
    }

    var totalInvested = Decimal.zero;
    var totalCurrentValue = Decimal.zero;

    final metrics = <_HoldingMetric>[];
    for (final holding in holdings) {
      final ltp = _marketFeed.currentQuote(holding.symbol).ltp;
      final currentVal = holding.currentValueAt(ltp);
      final pnl = currentVal - holding.totalInvested;

      totalInvested += holding.totalInvested;
      totalCurrentValue += currentVal;

      metrics.add(
        _HoldingMetric(
          holding: holding,
          currentValue: currentVal,
          pnl: pnl,
        ),
      );
    }

    final totalPnl = totalCurrentValue - totalInvested;
    final totalPnlPct = MoneyUtils.percentOf(totalPnl, totalInvested);

    summary.value = PortfolioSummary(
      totalInvested: totalInvested,
      currentValue: totalCurrentValue,
      totalPnl: totalPnl,
      totalPnlPercent: totalPnlPct,
    );

    final field = sortField.value;
    final asc = sortAscending.value;

    metrics.sort((a, b) {
      int cmp;
      switch (field) {
        case HoldingsSortField.pnl:
          cmp = a.pnl.compareTo(b.pnl);
        case HoldingsSortField.currentValue:
          cmp = a.currentValue.compareTo(b.currentValue);
        case HoldingsSortField.symbol:
          cmp = a.holding.symbol.compareTo(b.holding.symbol);
      }
      if (cmp == 0) {
        return a.holding.symbol.compareTo(b.holding.symbol);
      }
      return asc ? cmp : -cmp;
    });

    final nextSymbols = [for (final m in metrics) m.holding.symbol];
    if (!listEquals(nextSymbols, orderedSymbols.value)) {
      orderedSymbols.value = List<String>.unmodifiable(nextSymbols);
    }
  }

  void dispose() {
    _portfolio.removeListener(_onPortfolioChanged);
    for (final entry in _quoteListeners.entries) {
      _marketFeed.quoteListenable(entry.key).removeListener(entry.value);
    }
    _quoteListeners.clear();
    summary.dispose();
    orderedSymbols.dispose();
    sortField.dispose();
    sortAscending.dispose();
  }
}

class _HoldingMetric {
  const _HoldingMetric({
    required this.holding,
    required this.currentValue,
    required this.pnl,
  });

  final Holding holding;
  final Decimal currentValue;
  final Decimal pnl;
}
