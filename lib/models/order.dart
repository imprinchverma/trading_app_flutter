import 'package:decimal/decimal.dart';

/// Order side.
enum OrderSide { buy, sell }

/// A simulated executed market order.
class TradeOrder {
  const TradeOrder({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.executionPrice,
    required this.totalValue,
    required this.timestamp,
  });

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;
  final Decimal executionPrice;
  final Decimal totalValue;
  final DateTime timestamp;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'symbol': symbol,
      'side': side.name,
      'quantity': quantity,
      'executionPrice': executionPrice.toString(),
      'totalValue': totalValue.toString(),
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory TradeOrder.fromJson(Map<String, dynamic> json) {
    return TradeOrder(
      id: json['id'] as String,
      symbol: json['symbol'] as String,
      side: OrderSide.values.byName(json['side'] as String),
      quantity: json['quantity'] as int,
      executionPrice: Decimal.parse(json['executionPrice'] as String),
      totalValue: Decimal.parse(json['totalValue'] as String),
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }
}
