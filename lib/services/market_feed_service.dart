import 'dart:async';
import 'dart:math';

import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';

import '../core/constants/stock_catalog.dart';
import '../core/utils/money_utils.dart';
import '../models/stock_quote.dart';

/// Default ticks emitted per second for each stock.
const double kDefaultTicksPerSecondPerStock = 1.0;

class _QuoteNotifier extends ValueNotifier<StockQuote> {
  _QuoteNotifier(super.value);

  bool get isObserved => hasListeners;
}

/// Single source of truth for live market prices across the entire app.
///
/// Each stock symbol owns an isolated [ValueNotifier<StockQuote>] so UI widgets
/// listening to a specific stock rebuild only when that stock ticks.
class MarketFeedService {
  MarketFeedService({
    double initialTicksPerSecondPerStock = kDefaultTicksPerSecondPerStock,
    Random? random,
    bool autoStart = true,
  }) : _random = random ?? Random(),
       ticksPerSecondPerStock = ValueNotifier<double>(
         initialTicksPerSecondPerStock,
       ),
       isPaused = ValueNotifier<bool>(!autoStart),
       measuredTicksPerSecond = ValueNotifier<int>(0) {
    final now = DateTime.now();
    for (final stock in StockCatalog.all) {
      _quotes[stock.symbol] = _QuoteNotifier(
        StockQuote(
          symbol: stock.symbol,
          ltp: stock.startingPrice,
          previousClose: stock.startingPrice,
          previousLtp: stock.startingPrice,
          tickDirection: TickDirection.flat,
          updatedAt: now,
        ),
      );
    }

    if (autoStart) {
      start();
    }
  }

  final Random _random;
  final Map<String, _QuoteNotifier> _quotes = {};

  final ValueNotifier<double> ticksPerSecondPerStock;
  final ValueNotifier<bool> isPaused;
  final ValueNotifier<int> measuredTicksPerSecond;

  Timer? _tickTimer;
  Timer? _rateSampleTimer;
  double _pendingTicks = 0;
  int _roundRobinIndex = 0;
  int _ticksInCurrentWindow = 0;
  DateTime? _lastFrameTime;

  /// Returns the [ValueListenable<StockQuote>] for [symbol].
  ValueListenable<StockQuote> quoteListenable(String symbol) {
    final notifier = _quotes[symbol];
    if (notifier == null) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown stock symbol');
    }
    return notifier;
  }

  /// Whether any widget or controller is currently observing [symbol].
  bool hasListenersFor(String symbol) => _quotes[symbol]?.isObserved ?? false;

  /// Current snapshot for [symbol].
  StockQuote currentQuote(String symbol) => quoteListenable(symbol).value;

  /// Current snapshot map for all stocks.
  Map<String, StockQuote> get snapshot => {
    for (final entry in _quotes.entries) entry.key: entry.value.value,
  };

  /// Total configured ticks/sec across all 10 stocks.
  double get configuredTotalTicksPerSecond =>
      ticksPerSecondPerStock.value * StockCatalog.all.length;

  /// Starts or resumes the continuous mock feed.
  void start() {
    if (_tickTimer != null) return;
    isPaused.value = false;
    _lastFrameTime = DateTime.now();

    // 16ms cadence (~60Hz) prevents spawning excessive timers at stress rates
    // while accurately pacing anywhere from 0.2 to 20+ ticks/sec per stock.
    _tickTimer = Timer.periodic(
      const Duration(milliseconds: 16),
      (_) => _onTimerTick(),
    );

    _rateSampleTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      measuredTicksPerSecond.value = _ticksInCurrentWindow;
      _ticksInCurrentWindow = 0;
    });
  }

  /// Pauses tick emission without clearing current prices.
  void pause() {
    _tickTimer?.cancel();
    _tickTimer = null;
    _rateSampleTimer?.cancel();
    _rateSampleTimer = null;
    _pendingTicks = 0;
    _ticksInCurrentWindow = 0;
    measuredTicksPerSecond.value = 0;
    isPaused.value = true;
  }

  /// Toggles pause/resume state.
  void togglePause() {
    if (isPaused.value) {
      start();
    } else {
      pause();
    }
  }

  /// Updates the tick rate (ticks per second per stock).
  void setTickRate(double perStockPerSecond) {
    final clamped = perStockPerSecond.clamp(0.2, 20.0);
    ticksPerSecondPerStock.value = clamped;
  }

  /// Resets all prices back to their catalog starting prices.
  void resetPrices() {
    final now = DateTime.now();
    for (final stock in StockCatalog.all) {
      final notifier = _quotes[stock.symbol]!;
      notifier.value = StockQuote(
        symbol: stock.symbol,
        ltp: stock.startingPrice,
        previousClose: stock.startingPrice,
        previousLtp: stock.startingPrice,
        tickDirection: TickDirection.flat,
        updatedAt: now,
        tickSequence: notifier.value.tickSequence + 1,
      );
    }
  }

  /// Applies an explicit price tick for [symbol] (useful for deterministic tests).
  void applyPrice(String symbol, Decimal newPrice) {
    final notifier = _quotes[symbol];
    if (notifier == null) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown stock symbol');
    }
    final clamped = newPrice < Decimal.one ? Decimal.one : MoneyUtils.round(newPrice, scale: 2);
    final prev = notifier.value;
    final direction = clamped > prev.ltp
        ? TickDirection.up
        : (clamped < prev.ltp ? TickDirection.down : TickDirection.flat);

    notifier.value = prev.copyWith(
      ltp: clamped,
      previousLtp: prev.ltp,
      tickDirection: direction,
      updatedAt: DateTime.now(),
      tickSequence: prev.tickSequence + 1,
    );
    _ticksInCurrentWindow++;
  }

  /// Emits one random-walk tick for a specific [symbol] or the next symbol.
  void emitSingleTick({String? symbol}) {
    final targetSymbol =
        symbol ?? StockCatalog.symbols[_roundRobinIndex++ % StockCatalog.symbols.length];
    final current = _quotes[targetSymbol]!.value;

    // Scale step size gently with stock price (~0.01% to 0.12% in ₹0.05 ticks).
    final approxPrice = current.ltp.toDouble();
    final maxSteps = max(2, min(25, (approxPrice * 0.0012 / 0.05).round()));
    var stepCount = _random.nextInt(maxSteps) + 1;
    if (_random.nextBool()) {
      stepCount = -stepCount;
    }

    final delta = MoneyUtils.tickStep * Decimal.fromInt(stepCount);
    var nextPrice = current.ltp + delta;
    if (nextPrice < Decimal.one) {
      nextPrice = current.ltp + MoneyUtils.tickStep;
    }
    applyPrice(targetSymbol, nextPrice);
  }

  void _onTimerTick() {
    if (isPaused.value) return;
    final now = DateTime.now();
    final prevTime = _lastFrameTime ?? now;
    _lastFrameTime = now;

    final elapsedMs = now.difference(prevTime).inMilliseconds.clamp(0, 250);
    final totalRate = configuredTotalTicksPerSecond;
    _pendingTicks += totalRate * (elapsedMs / 1000.0);

    final ticksToEmit = _pendingTicks.floor();
    if (ticksToEmit <= 0) return;

    _pendingTicks -= ticksToEmit;
    // Shuffle starting offset slightly while iterating all stocks evenly.
    final count = min(ticksToEmit, 20);
    for (var i = 0; i < count; i++) {
      // Pick a stock with light jitter around round-robin so every stock updates
      // reliably at the configured per-stock rate.
      final offset = _random.nextInt(2);
      final idx = (_roundRobinIndex + offset) % StockCatalog.symbols.length;
      _roundRobinIndex = (_roundRobinIndex + 1) % StockCatalog.symbols.length;
      emitSingleTick(symbol: StockCatalog.symbols[idx]);
    }
  }

  /// Releases all timers and notifiers.
  void dispose() {
    pause();
    for (final notifier in _quotes.values) {
      notifier.dispose();
    }
    ticksPerSecondPerStock.dispose();
    isPaused.dispose();
    measuredTicksPerSecond.dispose();
  }
}
