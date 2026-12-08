import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/app_theme.dart';
import '../../../core/constants/stock_catalog.dart';
import '../../../widgets/stock_price_tile.dart';

/// Modal picker showing all 10 available stocks to add/remove from a watchlist.
class StockPickerSheet extends StatelessWidget {
  const StockPickerSheet({super.key, required this.watchlistId});

  final String watchlistId;

  static Future<void> show(BuildContext context, String watchlistId) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        builder: (_, scrollController) => _StockPickerBody(
          watchlistId: watchlistId,
          scrollController: scrollController,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _StockPickerBody extends StatelessWidget {
  const _StockPickerBody({
    required this.watchlistId,
    required this.scrollController,
  });

  final String watchlistId;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final watchlistCtrl = deps.watchlists;
    final marketFeed = deps.marketFeed;

    return ListenableBuilder(
      listenable: watchlistCtrl,
      builder: (context, _) {
        final watchlist = watchlistCtrl.watchlists
            .where((w) => w.id == watchlistId)
            .firstOrNull;
        final currentSymbols = watchlist?.symbols.toSet() ?? <String>{};

        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add Stocks${watchlist != null ? ' to ${watchlist.name}' : ''}',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${currentSymbols.length} of ${StockCatalog.all.length} selected',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView.separated(
                controller: scrollController,
                itemCount: StockCatalog.all.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  final stock = StockCatalog.all[index];
                  final isAdded = currentSymbols.contains(stock.symbol);

                  return StockPriceTile(
                    key: ValueKey('picker_${stock.symbol}'),
                    symbol: stock.symbol,
                    marketFeed: marketFeed,
                    showFlash: false,
                    onTap: () {
                      if (isAdded) {
                        watchlistCtrl.removeStock(watchlistId, stock.symbol);
                      } else {
                        watchlistCtrl.addStock(watchlistId, stock.symbol);
                      }
                    },
                    trailing: IconButton(
                      onPressed: () {
                        if (isAdded) {
                          watchlistCtrl.removeStock(watchlistId, stock.symbol);
                        } else {
                          watchlistCtrl.addStock(watchlistId, stock.symbol);
                        }
                      },
                      icon: Icon(
                        isAdded
                            ? Icons.check_circle_rounded
                            : Icons.add_circle_outline_rounded,
                        color: isAdded ? AppColors.gain : AppColors.accent,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
