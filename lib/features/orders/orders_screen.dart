import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../app/app_theme.dart';
import '../../core/constants/stock_catalog.dart';
import '../../core/utils/money_utils.dart';
import '../../models/order.dart';
import '../trade/buy_sell_ticket_screen.dart';

/// Persisted wallet balance and executed order history screen.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final portfolio = AppScope.of(context).portfolio;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Orders & Wallet'),
        actions: [
          IconButton(
            tooltip: 'New Order',
            onPressed: () => BuySellTicketScreen.open(
              context,
              initialSymbol: StockCatalog.symbols.first,
            ),
            icon: const Icon(Icons.add_shopping_cart_rounded),
          ),
          PopupMenuButton<String>(
            color: AppColors.surfaceElevated,
            onSelected: (value) {
              if (value == 'reset') {
                _confirmReset(context);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'reset',
                child: Text('Reset Demo Wallet & Portfolio'),
              ),
            ],
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: portfolio,
        builder: (context, _) {
          final orders = portfolio.orders;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'AVAILABLE WALLET BALANCE',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              MoneyUtils.formatInr(portfolio.walletBalance),
                              style: AppTheme.tabularNumberStyle.copyWith(
                                color: AppColors.accent,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        FilledButton.icon(
                          onPressed: () => BuySellTicketScreen.open(
                            context,
                            initialSymbol: StockCatalog.symbols.first,
                          ),
                          icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                          label: const Text('Trade'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Divider(),
              Expanded(
                child: orders.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.receipt_long_rounded,
                                size: 46,
                                color: AppColors.textMuted,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'No executed orders yet',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Your buy and sell trades will appear here and persist across restarts.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: orders.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (context, index) {
                          final order = orders[index];
                          final isBuy = order.side == OrderSide.buy;
                          final sideColor =
                              isBuy ? AppColors.gain : AppColors.loss;
                          final time =
                              '${order.timestamp.hour.toString().padLeft(2, '0')}:'
                              '${order.timestamp.minute.toString().padLeft(2, '0')}:'
                              '${order.timestamp.second.toString().padLeft(2, '0')}';

                          return ListTile(
                            onTap: () => BuySellTicketScreen.open(
                              context,
                              initialSymbol: order.symbol,
                              initialSide: order.side,
                            ),
                            title: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: sideColor.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    isBuy ? 'BUY' : 'SELL',
                                    style: TextStyle(
                                      color: sideColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  order.symbol,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  MoneyUtils.formatInr(order.totalValue),
                                  style: AppTheme.tabularNumberStyle.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${order.quantity} qty @ ${MoneyUtils.formatInr(order.executionPrice)}',
                                    style: AppTheme.tabularNumberStyle.copyWith(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    time,
                                    style: AppTheme.tabularNumberStyle.copyWith(
                                      color: AppColors.textMuted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context) async {
    final portfolio = AppScope.of(context).portfolio;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Reset Demo Account?'),
        content: const Text(
          'This will clear all holdings and order history and restore your wallet balance to ₹10,00,000.00.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.loss),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      portfolio.resetAccount();
    }
  }
}
