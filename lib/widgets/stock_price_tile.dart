import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../core/constants/stock_catalog.dart';
import '../core/utils/money_utils.dart';
import '../models/stock_quote.dart';
import '../services/market_feed_service.dart';

/// A dense, zero-jank stock row that isolates live quote rebuilds and flash
/// animations exclusively to the price cell.
class StockPriceTile extends StatelessWidget {
  const StockPriceTile({
    super.key,
    required this.symbol,
    required this.marketFeed,
    required this.onTap,
    this.leading,
    this.trailing,
    this.showFlash = true,
  });

  final String symbol;
  final MarketFeedService marketFeed;
  final VoidCallback onTap;
  final Widget? leading;
  final Widget? trailing;
  final bool showFlash;

  @override
  Widget build(BuildContext context) {
    final stock = StockCatalog.find(symbol);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Text(
                          symbol,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Text(
                            'NSE',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (stock != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        stock.companyName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              LiveQuoteCell(
                symbol: symbol,
                marketFeed: marketFeed,
                showFlash: showFlash,
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Isolated price + change cell subscribed solely to a single symbol's
/// [ValueListenable<StockQuote>].
class LiveQuoteCell extends StatefulWidget {
  const LiveQuoteCell({
    super.key,
    required this.symbol,
    required this.marketFeed,
    this.showFlash = true,
  });

  final String symbol;
  final MarketFeedService marketFeed;
  final bool showFlash;

  @override
  State<LiveQuoteCell> createState() => _LiveQuoteCellState();
}

class _LiveQuoteCellState extends State<LiveQuoteCell>
    with SingleTickerProviderStateMixin {
  late ValueListenable<StockQuote> _listenable;
  late StockQuote _quote;
  late AnimationController _flashController;
  TickDirection _lastFlashDirection = TickDirection.flat;

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _listenable = widget.marketFeed.quoteListenable(widget.symbol);
    _quote = _listenable.value;
    _listenable.addListener(_onQuoteUpdate);
  }

  @override
  void didUpdateWidget(LiveQuoteCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.symbol != widget.symbol ||
        oldWidget.marketFeed != widget.marketFeed) {
      _listenable.removeListener(_onQuoteUpdate);
      _listenable = widget.marketFeed.quoteListenable(widget.symbol);
      _quote = _listenable.value;
      _lastFlashDirection = TickDirection.flat;
      _flashController.reset();
      _listenable.addListener(_onQuoteUpdate);
    }
  }

  void _onQuoteUpdate() {
    final next = _listenable.value;
    if (!mounted) return;
    if (widget.showFlash && next.tickDirection != TickDirection.flat) {
      _lastFlashDirection = next.tickDirection;
      _flashController.forward(from: 0);
    }
    setState(() {
      _quote = next;
    });
  }

  @override
  void dispose() {
    _listenable.removeListener(_onQuoteUpdate);
    _flashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dayColor = _quote.isPositive ? AppColors.gain : AppColors.loss;
    final flashBaseColor = switch (_lastFlashDirection) {
      TickDirection.up => AppColors.gain,
      TickDirection.down => AppColors.loss,
      TickDirection.flat => Colors.transparent,
    };

    final priceContent = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_quote.tickDirection != TickDirection.flat) ...[
              Icon(
                _quote.tickDirection == TickDirection.up
                    ? Icons.arrow_drop_up
                    : Icons.arrow_drop_down,
                size: 18,
                color: _quote.tickDirection == TickDirection.up
                    ? AppColors.gain
                    : AppColors.loss,
              ),
            ],
            Text(
              MoneyUtils.formatInr(_quote.ltp),
              style: AppTheme.tabularNumberStyle.copyWith(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          '${MoneyUtils.formatInr(_quote.change, showSign: true, includeSymbol: false)} '
          '(${MoneyUtils.formatPercent(_quote.changePercent)})',
          style: AppTheme.tabularNumberStyle.copyWith(
            color: dayColor,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );

    if (!widget.showFlash) {
      return priceContent;
    }

    return AnimatedBuilder(
      animation: _flashController,
      builder: (context, child) {
        final opacity = (1.0 - _flashController.value) * 0.28;
        final bgColor = _flashController.isAnimating && opacity > 0
            ? flashBaseColor.withValues(alpha: opacity)
            : Colors.transparent;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: child,
          ),
        );
      },
      child: priceContent,
    );
  }
}
