import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../app/app_theme.dart';
import '../../core/utils/money_utils.dart';
import '../../models/order.dart';

/// Confirmation screen shown immediately after a simulated market order fills.
class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({super.key, required this.order});

  final TradeOrder order;

  @override
  Widget build(BuildContext context) {
    final portfolio = AppScope.of(context).portfolio;
    final isBuy = order.side == OrderSide.buy;
    final sideColor = isBuy ? AppColors.gain : AppColors.loss;
    final updatedHolding = portfolio.holdingFor(order.symbol);

    final timeStr =
        '${order.timestamp.hour.toString().padLeft(2, '0')}:'
        '${order.timestamp.minute.toString().padLeft(2, '0')}:'
        '${order.timestamp.second.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Confirmation'),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: sideColor.withValues(alpha: 0.16),
                        border: Border.all(color: sideColor, width: 2),
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        color: sideColor,
                        size: 38,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '${isBuy ? 'Buy' : 'Sell'} Order Executed',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${order.quantity} share(s) of ${order.symbol} @ ${MoneyUtils.formatInr(order.executionPrice)}',
                    textAlign: TextAlign.center,
                    style: AppTheme.tabularNumberStyle.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _ConfirmRow(label: 'Order ID', value: order.id),
                          const SizedBox(height: 10),
                          _ConfirmRow(
                            label: 'Side',
                            value: isBuy ? 'BUY' : 'SELL',
                            valueColor: sideColor,
                          ),
                          const SizedBox(height: 10),
                          _ConfirmRow(label: 'Symbol', value: order.symbol),
                          const SizedBox(height: 10),
                          _ConfirmRow(
                            label: 'Quantity',
                            value: '${order.quantity}',
                          ),
                          const SizedBox(height: 10),
                          _ConfirmRow(
                            label: 'Execution LTP',
                            value: MoneyUtils.formatInr(order.executionPrice),
                          ),
                          const SizedBox(height: 10),
                          _ConfirmRow(
                            label: 'Total Order Value',
                            value: MoneyUtils.formatInr(order.totalValue),
                          ),
                          const SizedBox(height: 10),
                          _ConfirmRow(label: 'Executed At', value: timeStr),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Divider(),
                          ),
                          _ConfirmRow(
                            label: 'Updated Wallet Balance',
                            value: MoneyUtils.formatInr(
                              portfolio.walletBalance,
                            ),
                            valueColor: AppColors.accent,
                          ),
                          const SizedBox(height: 10),
                          _ConfirmRow(
                            label: 'Current Position (${order.symbol})',
                            value: updatedHolding != null
                                ? '${updatedHolding.quantity} @ ${MoneyUtils.formatInr(updatedHolding.avgCost)}'
                                : '0 (Closed)',
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfirmRow extends StatelessWidget {
  const _ConfirmRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.tabularNumberStyle.copyWith(
              color: valueColor ?? AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
