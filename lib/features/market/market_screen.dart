import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../app/app_theme.dart';
import '../../core/constants/stock_catalog.dart';
import '../../widgets/stock_price_tile.dart';
import '../../widgets/tick_rate_sheet.dart';
import '../trade/buy_sell_ticket_screen.dart';

/// Feature 2: Continuously updating Live Prices Mimic across all 10 stocks.
class MarketScreen extends StatelessWidget {
  const MarketScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final marketFeed = deps.marketFeed;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Market'),
        actions: [
          _FeedStatusPill(
            onTap: () => TickRateSheet.show(context, marketFeed),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(
                top: BorderSide(color: AppColors.border),
                bottom: BorderSide(color: AppColors.border),
              ),
            ),
            child: const Row(
              children: [
                Expanded(
                  child: Text(
                    'SYMBOL / NSE',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
                Text(
                  'LTP / DAY CHG',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: StockCatalog.symbols.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, index) {
                final symbol = StockCatalog.symbols[index];
                return StockPriceTile(
                  key: ValueKey('market_$symbol'),
                  symbol: symbol,
                  marketFeed: marketFeed,
                  onTap: () => BuySellTicketScreen.open(
                    context,
                    initialSymbol: symbol,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedStatusPill extends StatelessWidget {
  const _FeedStatusPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final marketFeed = AppScope.of(context).marketFeed;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: ValueListenableBuilder<bool>(
          valueListenable: marketFeed.isPaused,
          builder: (context, paused, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: paused ? AppColors.warning : AppColors.gain,
                  ),
                ),
                const SizedBox(width: 6),
                ValueListenableBuilder<double>(
                  valueListenable: marketFeed.ticksPerSecondPerStock,
                  builder: (context, rate, _) {
                    final total = (rate * 10).round();
                    return Text(
                      paused ? 'PAUSED' : '$total ticks/s',
                      style: AppTheme.tabularNumberStyle.copyWith(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  },
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.tune_rounded,
                  size: 14,
                  color: AppColors.textSecondary,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
