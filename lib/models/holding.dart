import 'package:decimal/decimal.dart';
import '../core/utils/money_utils.dart';

/// A stock position held in the user's portfolio.
///
/// Stores exact [totalInvested] to 2 decimal places (paise) so that
/// `sum(row.invested) == summary.totalInvested` and
/// `sum(row.pnl) == summary.totalPnl` hold without rounding drift.
class Holding {
  const Holding({
    required this.symbol,
    required this.quantity,
    required this.totalInvested,
  });

  final String symbol;
  final int quantity;
  final Decimal totalInvested;

  /// Weighted average buy cost per share, rounded to 2 decimal places.
  Decimal get avgCost {
    if (quantity <= 0) return Decimal.zero;
    return MoneyUtils.divide(totalInvested, Decimal.fromInt(quantity), scale: 2);
  }

  /// Current market value at [ltp].
  Decimal currentValueAt(Decimal ltp) {
    return MoneyUtils.round(ltp * Decimal.fromInt(quantity), scale: 2);
  }

  /// Unrealized profit/loss in ₹ at [ltp].
  Decimal pnlAt(Decimal ltp) {
    return currentValueAt(ltp) - totalInvested;
  }

  /// Unrealized profit/loss percentage at [ltp].
  Decimal pnlPercentAt(Decimal ltp) {
    return MoneyUtils.percentOf(pnlAt(ltp), totalInvested);
  }

  Map<String, dynamic> toJson() {
    return {
      'symbol': symbol,
      'quantity': quantity,
      'totalInvested': totalInvested.toString(),
    };
  }

  factory Holding.fromJson(Map<String, dynamic> json) {
    return Holding(
      symbol: json['symbol'] as String,
      quantity: json['quantity'] as int,
      totalInvested: Decimal.parse(json['totalInvested'] as String),
    );
  }
}
