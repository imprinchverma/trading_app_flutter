import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../app/app_theme.dart';
import '../../core/constants/stock_catalog.dart';
import '../../core/utils/money_utils.dart';
import '../../models/order.dart';
import '../../models/stock_quote.dart';
import 'order_confirmation_screen.dart';

/// Feature 3: Simulated market Buy/Sell order ticket with real-time LTP,
/// live projected order value, and inline validation.
class BuySellTicketScreen extends StatefulWidget {
  const BuySellTicketScreen({
    super.key,
    required this.initialSymbol,
    this.initialSide = OrderSide.buy,
  });

  final String initialSymbol;
  final OrderSide initialSide;

  static Future<void> open(
    BuildContext context, {
    required String initialSymbol,
    OrderSide initialSide = OrderSide.buy,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BuySellTicketScreen(
          initialSymbol: initialSymbol,
          initialSide: initialSide,
        ),
      ),
    );
  }

  @override
  State<BuySellTicketScreen> createState() => _BuySellTicketScreenState();
}

class _BuySellTicketScreenState extends State<BuySellTicketScreen> {
  late String _selectedSymbol;
  late OrderSide _side;
  late final TextEditingController _qtyController;
  bool _hasEditedQuantity = false;

  @override
  void initState() {
    super.initState();
    _selectedSymbol = StockCatalog.bySymbol.containsKey(widget.initialSymbol)
        ? widget.initialSymbol
        : StockCatalog.symbols.first;
    _side = widget.initialSide;
    _qtyController = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  void _setQuantityText(String value) {
    _hasEditedQuantity = true;
    _qtyController.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  void _submitOrder() {
    final deps = AppScope.of(context);
    final result = deps.portfolio.placeOrder(
      symbol: _selectedSymbol,
      side: _side,
      rawQuantity: _qtyController.text,
    );

    if (!result.success || result.order == null) {
      setState(() {
        _hasEditedQuantity = true;
      });
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(result.errorMessage ?? 'Order could not be placed'),
          ),
        );
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OrderConfirmationScreen(order: result.order!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final marketFeed = deps.marketFeed;
    final portfolio = deps.portfolio;
    final stock = StockCatalog.find(_selectedSymbol);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Ticket'),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([portfolio, _qtyController]),
        builder: (context, _) {
          final heldQty = portfolio.heldQuantity(_selectedSymbol);
          final holding = portfolio.holdingFor(_selectedSymbol);

          return ValueListenableBuilder<StockQuote>(
            valueListenable: marketFeed.quoteListenable(_selectedSymbol),
            builder: (context, quote, _) {
              final validation = portfolio.validateOrder(
                symbol: _selectedSymbol,
                side: _side,
                rawQuantity: _qtyController.text,
                currentLtp: quote.ltp,
              );

              final showInlineError =
                  !validation.isValid &&
                  (_qtyController.text.trim().isNotEmpty || _hasEditedQuantity);

              final isBuy = _side == OrderSide.buy;
              final actionColor = isBuy ? AppColors.gain : AppColors.loss;

              return Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Stock selector + live LTP header card
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<String>(
                                            value: _selectedSymbol,
                                            dropdownColor:
                                                AppColors.surfaceElevated,
                                            icon: const Icon(
                                              Icons.keyboard_arrow_down_rounded,
                                              color: AppColors.textSecondary,
                                            ),
                                            style: const TextStyle(
                                              color: AppColors.textPrimary,
                                              fontSize: 18,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            items: [
                                              for (final s in StockCatalog.all)
                                                DropdownMenuItem<String>(
                                                  value: s.symbol,
                                                  child: Text(s.symbol),
                                                ),
                                            ],
                                            onChanged: (next) {
                                              if (next != null) {
                                                setState(
                                                  () => _selectedSymbol = next,
                                                );
                                              }
                                            },
                                          ),
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (quote.tickDirection !=
                                                  TickDirection.flat)
                                                Icon(
                                                  quote.tickDirection ==
                                                          TickDirection.up
                                                      ? Icons.arrow_drop_up
                                                      : Icons.arrow_drop_down,
                                                  color:
                                                      quote.tickDirection ==
                                                          TickDirection.up
                                                      ? AppColors.gain
                                                      : AppColors.loss,
                                                  size: 20,
                                                ),
                                              Text(
                                                MoneyUtils.formatInr(quote.ltp),
                                                style: AppTheme
                                                    .tabularNumberStyle
                                                    .copyWith(
                                                      color:
                                                          AppColors.textPrimary,
                                                      fontSize: 20,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                            ],
                                          ),
                                          Text(
                                            '${MoneyUtils.formatInr(quote.change, showSign: true, includeSymbol: false)} '
                                            '(${MoneyUtils.formatPercent(quote.changePercent)})',
                                            style: AppTheme.tabularNumberStyle
                                                .copyWith(
                                                  color: quote.isPositive
                                                      ? AppColors.gain
                                                      : AppColors.loss,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  if (stock != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      '${stock.companyName} • ${stock.sector}',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Buy / Sell side toggle
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _SideTabButton(
                                    label: 'BUY',
                                    selected: isBuy,
                                    activeColor: AppColors.gain,
                                    onTap: () =>
                                        setState(() => _side = OrderSide.buy),
                                  ),
                                ),
                                Expanded(
                                  child: _SideTabButton(
                                    label: 'SELL',
                                    selected: !isBuy,
                                    activeColor: AppColors.loss,
                                    onTap: () =>
                                        setState(() => _side = OrderSide.sell),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Quantity input card
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'Quantity (Market Order)',
                                        style: TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        'Held: $heldQty shares',
                                        style: AppTheme.tabularNumberStyle
                                            .copyWith(
                                              color: heldQty > 0
                                                  ? AppColors.accent
                                                  : AppColors.textMuted,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  TextField(
                                    controller: _qtyController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                          signed: true,
                                        ),
                                    style: AppTheme.tabularNumberStyle.copyWith(
                                      color: AppColors.textPrimary,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    onChanged: (_) {
                                      if (!_hasEditedQuantity) {
                                        setState(
                                          () => _hasEditedQuantity = true,
                                        );
                                      }
                                    },
                                    decoration: InputDecoration(
                                      hintText: 'Enter shares',
                                      suffixText: 'SHARES',
                                      suffixStyle: const TextStyle(
                                        color: AppColors.textMuted,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      errorText: showInlineError
                                          ? validation.errorMessage
                                          : null,
                                      errorMaxLines: 2,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final preset in const [
                                        '1',
                                        '5',
                                        '10',
                                        '25',
                                        '50',
                                      ])
                                        ActionChip(
                                          label: Text(preset),
                                          backgroundColor:
                                              AppColors.surfaceElevated,
                                          side: const BorderSide(
                                            color: AppColors.border,
                                          ),
                                          labelStyle: AppTheme
                                              .tabularNumberStyle
                                              .copyWith(
                                                color: AppColors.textPrimary,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                          onPressed: () =>
                                              _setQuantityText(preset),
                                        ),
                                      if (!isBuy && heldQty > 0)
                                        ActionChip(
                                          label: Text('Max ($heldQty)'),
                                          backgroundColor: AppColors.lossSoft,
                                          side: const BorderSide(
                                            color: AppColors.loss,
                                          ),
                                          labelStyle: AppTheme
                                              .tabularNumberStyle
                                              .copyWith(
                                                color: AppColors.loss,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                          onPressed: () =>
                                              _setQuantityText('$heldQty'),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Order breakdown & margin card
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  _InfoRow(
                                    label: 'Live Execution Price (LTP)',
                                    value: MoneyUtils.formatInr(quote.ltp),
                                  ),
                                  const SizedBox(height: 10),
                                  _InfoRow(
                                    label: 'Estimated Order Value',
                                    value: validation.projectedValue != null
                                        ? MoneyUtils.formatInr(
                                            validation.projectedValue!,
                                          )
                                        : '—',
                                    valueStyle: AppTheme.tabularNumberStyle
                                        .copyWith(
                                          color: AppColors.textPrimary,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 12),
                                    child: Divider(),
                                  ),
                                  _InfoRow(
                                    label: 'Available Wallet Balance',
                                    value: MoneyUtils.formatInr(
                                      portfolio.walletBalance,
                                    ),
                                    valueColor: AppColors.accent,
                                  ),
                                  if (holding != null) ...[
                                    const SizedBox(height: 8),
                                    _InfoRow(
                                      label: 'Avg Holding Cost',
                                      value: MoneyUtils.formatInr(
                                        holding.avgCost,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(top: BorderSide(color: AppColors.border)),
                    ),
                    child: SafeArea(
                      top: false,
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                          onPressed: validation.isValid ? _submitOrder : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: actionColor,
                            disabledBackgroundColor: AppColors.surfaceElevated,
                            disabledForegroundColor: AppColors.textMuted,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            isBuy
                                ? 'BUY $_selectedSymbol'
                                : 'SELL $_selectedSymbol',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _SideTabButton extends StatelessWidget {
  const _SideTabButton({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.background : AppColors.textSecondary,
            fontSize: 14,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.valueStyle,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
          ),
        ),
        Text(
          value,
          style:
              valueStyle ??
              AppTheme.tabularNumberStyle.copyWith(
                color: valueColor ?? AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}
