import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../app/app_theme.dart';
import '../../core/utils/money_utils.dart';
import '../../models/holding.dart';
import '../../models/stock_quote.dart';
import '../../services/market_feed_service.dart';
import '../../state/live_holdings_coordinator.dart';
import '../../state/portfolio_controller.dart';
import '../../widgets/tick_rate_sheet.dart';
import '../trade/buy_sell_ticket_screen.dart';

/// Feature 4: Portfolio Holdings screen with real-time P&L per row,
/// dynamic sorting (default P&L descending), and exact aggregate summary.
class HoldingsScreen extends StatelessWidget {
  const HoldingsScreen({super.key, this.onBrowseMarket});

  final VoidCallback? onBrowseMarket;

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final coordinator = deps.holdingsCoordinator;
    final portfolio = deps.portfolio;
    final marketFeed = deps.marketFeed;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Holdings'),
        actions: [
          IconButton(
            tooltip: 'Feed Speed',
            onPressed: () => TickRateSheet.show(context, marketFeed),
            icon: const Icon(Icons.speed_rounded),
          ),
        ],
      ),
      body: ValueListenableBuilder<List<String>>(
        valueListenable: coordinator.orderedSymbols,
        builder: (context, symbols, _) {
          if (symbols.isEmpty) {
            return _EmptyHoldingsState(onBrowseMarket: onBrowseMarket);
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: _AggregateSummaryCard(coordinator: coordinator),
              ),
              _SortBar(coordinator: coordinator),
              const Divider(),
              Expanded(
                child: ListView.separated(
                  itemCount: symbols.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, index) {
                    final symbol = symbols[index];
                    return _HoldingRow(
                      key: ValueKey('holding_$symbol'),
                      symbol: symbol,
                      portfolio: portfolio,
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
          );
        },
      ),
    );
  }
}

class _AggregateSummaryCard extends StatelessWidget {
  const _AggregateSummaryCard({required this.coordinator});

  final LiveHoldingsCoordinator coordinator;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PortfolioSummary>(
      valueListenable: coordinator.summary,
      builder: (context, summary, _) {
        final pnlColor = summary.isPositive ? AppColors.gain : AppColors.loss;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _SummaryMetric(
                        label: 'TOTAL INVESTED',
                        value: MoneyUtils.formatInr(summary.totalInvested),
                      ),
                    ),
                    Expanded(
                      child: _SummaryMetric(
                        label: 'CURRENT VALUE',
                        value: MoneyUtils.formatInr(summary.currentValue),
                        alignEnd: true,
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total P&L',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${MoneyUtils.formatInr(summary.totalPnl, showSign: true)} '
                      '(${MoneyUtils.formatPercent(summary.totalPnlPercent)})',
                      style: AppTheme.tabularNumberStyle.copyWith(
                        color: pnlColor,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTheme.tabularNumberStyle.copyWith(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _SortBar extends StatelessWidget {
  const _SortBar({required this.coordinator});

  final LiveHoldingsCoordinator coordinator;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HoldingsSortField>(
      valueListenable: coordinator.sortField,
      builder: (context, activeField, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: coordinator.sortAscending,
          builder: (context, ascending, _) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: [
                  const Text(
                    'Sort:',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SortChip(
                    label: 'P&L',
                    selected: activeField == HoldingsSortField.pnl,
                    ascending: ascending,
                    onTap: () => coordinator.setSort(HoldingsSortField.pnl),
                  ),
                  const SizedBox(width: 8),
                  _SortChip(
                    label: 'Value',
                    selected: activeField == HoldingsSortField.currentValue,
                    ascending: ascending,
                    onTap: () =>
                        coordinator.setSort(HoldingsSortField.currentValue),
                  ),
                  const SizedBox(width: 8),
                  _SortChip(
                    label: 'Symbol',
                    selected: activeField == HoldingsSortField.symbol,
                    ascending: ascending,
                    onTap: () => coordinator.setSort(HoldingsSortField.symbol),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.label,
    required this.selected,
    required this.ascending,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool ascending;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          if (selected) ...[
            const SizedBox(width: 4),
            Icon(
              ascending
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              size: 13,
              color: AppColors.accent,
            ),
          ],
        ],
      ),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.accent.withValues(alpha: 0.18),
      backgroundColor: AppColors.surface,
      labelStyle: TextStyle(
        color: selected ? AppColors.accent : AppColors.textSecondary,
        fontSize: 12,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      side: BorderSide(
        color: selected ? AppColors.accent : AppColors.border,
      ),
    );
  }
}

class _HoldingRow extends StatelessWidget {
  const _HoldingRow({
    super.key,
    required this.symbol,
    required this.portfolio,
    required this.marketFeed,
    required this.onTap,
  });

  final String symbol;
  final PortfolioController portfolio;
  final MarketFeedService marketFeed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: portfolio,
      builder: (context, _) {
        final Holding? holding = portfolio.holdingFor(symbol);
        if (holding == null) return const SizedBox.shrink();

        return InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: ValueListenableBuilder<StockQuote>(
              valueListenable: marketFeed.quoteListenable(symbol),
              builder: (context, quote, _) {
                final currentVal = holding.currentValueAt(quote.ltp);
                final pnl = holding.pnlAt(quote.ltp);
                final pnlPct = holding.pnlPercentAt(quote.ltp);
                final pnlColor =
                    pnl >= MoneyUtils.zero ? AppColors.gain : AppColors.loss;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Text(
                              holding.symbol,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                '${holding.quantity} qty',
                                style: AppTheme.tabularNumberStyle.copyWith(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${MoneyUtils.formatInr(pnl, showSign: true)} '
                          '(${MoneyUtils.formatPercent(pnlPct)})',
                          style: AppTheme.tabularNumberStyle.copyWith(
                            color: pnlColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Avg ${MoneyUtils.formatInr(holding.avgCost)}  •  LTP ${MoneyUtils.formatInr(quote.ltp)}',
                          style: AppTheme.tabularNumberStyle.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          'Val ${MoneyUtils.formatInr(currentVal)}',
                          style: AppTheme.tabularNumberStyle.copyWith(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _EmptyHoldingsState extends StatelessWidget {
  const _EmptyHoldingsState({this.onBrowseMarket});

  final VoidCallback? onBrowseMarket;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.pie_chart_outline_rounded,
              size: 48,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 12),
            const Text(
              'No holdings yet',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Place a Buy order from a watchlist or the live market to build your portfolio.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onBrowseMarket ??
                  () => BuySellTicketScreen.open(
                    context,
                    initialSymbol: 'RELIANCE',
                  ),
              icon: const Icon(Icons.trending_up_rounded),
              label: const Text('Explore Market'),
            ),
          ],
        ),
      ),
    );
  }
}
