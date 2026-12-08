import 'package:decimal/decimal.dart';
import 'package:rational/rational.dart';

/// Exact base-10 arithmetic and Indian Rupee (INR) formatting utilities.
///
/// All monetary math operates directly on [Decimal] and [Rational] without
/// converting through `double`, avoiding IEEE-754 floating-point drift.
class MoneyUtils {
  MoneyUtils._();

  static final Decimal zero = Decimal.zero;
  static final Decimal oneHundred = Decimal.fromInt(100);
  static final Decimal tickStep = Decimal.parse('0.05');

  /// Rounds [value] to [scale] decimal places using half-up rounding.
  static Decimal round(Decimal value, {int scale = 2}) {
    return value.round(scale: scale);
  }

  /// Converts a [Rational] to [Decimal] rounded half-up to [scale] decimals.
  static Decimal rationalToDecimal(Rational rational, {int scale = 2}) {
    // Request extra digits before rounding so half-up is accurate even for
    // repeating decimals (e.g. 100.00 / 3 -> 33.33).
    final expanded = rational.toDecimal(scaleOnInfinitePrecision: scale + 6);
    return expanded.round(scale: scale);
  }

  /// Safely divides [numerator] by [denominator] and rounds to [scale] decimals.
  static Decimal divide(
    Decimal numerator,
    Decimal denominator, {
    int scale = 2,
  }) {
    if (denominator == Decimal.zero) {
      return Decimal.zero;
    }
    return rationalToDecimal(numerator / denominator, scale: scale);
  }

  /// Calculates `(part / whole) * 100` rounded to 2 decimal places.
  static Decimal percentOf(Decimal part, Decimal whole) {
    if (whole == Decimal.zero) {
      return Decimal.zero;
    }
    final pct = (part * oneHundred) / whole;
    return rationalToDecimal(pct, scale: 2);
  }

  /// Formats a [Decimal] amount in Indian numbering system (`₹1,23,456.78`).
  static String formatInr(
    Decimal value, {
    bool showSign = false,
    bool includeSymbol = true,
    int decimals = 2,
  }) {
    final rounded = value.round(scale: decimals);
    final isNegative = rounded < Decimal.zero;
    final absVal = rounded.abs();

    final fixed = absVal.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final fracPart = parts.length > 1 ? '.${parts[1]}' : '';

    final groupedInt = _formatIndianGrouping(intPart);
    final sign = isNegative ? '-' : (showSign && rounded > Decimal.zero ? '+' : '');
    final symbol = includeSymbol ? '₹' : '';

    return '$sign$symbol$groupedInt$fracPart';
  }

  /// Formats a [Decimal] percentage (`+1.25%` or `-0.40%`).
  static String formatPercent(Decimal value, {bool showSign = true}) {
    final rounded = value.round(scale: 2);
    final sign = rounded > Decimal.zero && showSign ? '+' : '';
    return '$sign${rounded.toStringAsFixed(2)}%';
  }

  static String _formatIndianGrouping(String digits) {
    if (digits.length <= 3) {
      return digits;
    }
    final lastThree = digits.substring(digits.length - 3);
    final remaining = digits.substring(0, digits.length - 3);
    final buffer = StringBuffer();
    for (var i = 0; i < remaining.length; i++) {
      final posFromRight = remaining.length - i;
      buffer.write(remaining[i]);
      if (posFromRight > 1 && posFromRight.isOdd) {
        buffer.write(',');
      }
    }
    buffer.write(',');
    buffer.write(lastThree);
    return buffer.toString();
  }
}
