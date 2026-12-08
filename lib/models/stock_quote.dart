import 'package:decimal/decimal.dart';
import '../core/utils/money_utils.dart';

/// Direction of the most recent price tick relative to the previous tick.
enum TickDirection { up, down, flat }

/// Immutable snapshot of a stock's live market quote.
class StockQuote {
  const StockQuote({
    required this.symbol,
    required this.ltp,
    required this.previousClose,
    required this.previousLtp,
    required this.tickDirection,
    required this.updatedAt,
    this.tickSequence = 0,
  });

  final String symbol;
  final Decimal ltp;
  final Decimal previousClose;
  final Decimal previousLtp;
  final TickDirection tickDirection;
  final DateTime updatedAt;
  final int tickSequence;

  /// Day change (`ltp - previousClose`).
  Decimal get change => ltp - previousClose;

  /// Day change percentage `((ltp - previousClose) / previousClose) * 100`.
  Decimal get changePercent => MoneyUtils.percentOf(change, previousClose);

  bool get isPositive => change >= Decimal.zero;

  StockQuote copyWith({
    Decimal? ltp,
    Decimal? previousLtp,
    TickDirection? tickDirection,
    DateTime? updatedAt,
    int? tickSequence,
  }) {
    return StockQuote(
      symbol: symbol,
      ltp: ltp ?? this.ltp,
      previousClose: previousClose,
      previousLtp: previousLtp ?? this.previousLtp,
      tickDirection: tickDirection ?? this.tickDirection,
      updatedAt: updatedAt ?? this.updatedAt,
      tickSequence: tickSequence ?? this.tickSequence,
    );
  }
}
