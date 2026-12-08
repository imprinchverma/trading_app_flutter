import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../app/app_theme.dart';
import '../../core/constants/stock_catalog.dart';
import '../../models/watchlist.dart';
import '../../widgets/stock_price_tile.dart';
import '../../widgets/tick_rate_sheet.dart';
import '../trade/buy_sell_ticket_screen.dart';
import 'widgets/stock_picker_sheet.dart';
import 'widgets/watchlist_dialogs.dart';

/// Feature 1: Multi-watchlist manager with drag reorder, remove, add picker,
/// and live in-place price updates.
class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final watchlistCtrl = deps.watchlists;
    final marketFeed = deps.marketFeed;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Watchlists'),
        actions: [
          IconButton(
            tooltip: 'Feed Speed',
            onPressed: () => TickRateSheet.show(context, marketFeed),
            icon: const Icon(Icons.speed_rounded),
          ),
          IconButton(
            tooltip: 'Create Watchlist',
            onPressed: () => showCreateWatchlistDialog(context, watchlistCtrl),
            icon: const Icon(Icons.playlist_add_rounded),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: watchlistCtrl,
        builder: (context, _) {
          final watchlists = watchlistCtrl.watchlists;
          final active = watchlistCtrl.activeWatchlist;

          if (watchlists.isEmpty || active == null) {
            return _NoWatchlistsEmptyState(
              onCreate: () => showCreateWatchlistDialog(context, watchlistCtrl),
            );
          }

          return Column(
            children: [
              _WatchlistTabsBar(
                watchlists: watchlists,
                activeId: active.id,
                onSelect: watchlistCtrl.selectWatchlist,
                onCreate: () =>
                    showCreateWatchlistDialog(context, watchlistCtrl),
              ),
              _ActiveWatchlistToolbar(
                watchlist: active,
                onAddStocks: () => StockPickerSheet.show(context, active.id),
                onRename: () =>
                    showRenameWatchlistDialog(context, watchlistCtrl, active),
                onDelete: () =>
                    showDeleteWatchlistDialog(context, watchlistCtrl, active),
              ),
              const Divider(),
              Expanded(
                child: active.symbols.isEmpty
                    ? _EmptyWatchlistState(
                        watchlistName: active.name,
                        onAddStocks: () =>
                            StockPickerSheet.show(context, active.id),
                      )
                    : ReorderableListView.builder(
                        buildDefaultDragHandles: false,
                        itemCount: active.symbols.length,
                        onReorderItem: (oldIndex, newIndex) {
                          watchlistCtrl.reorderStock(
                            active.id,
                            oldIndex,
                            newIndex,
                          );
                        },
                        proxyDecorator: (child, index, animation) {
                          return Material(
                            color: AppColors.surfaceElevated,
                            elevation: 6,
                            borderRadius: BorderRadius.circular(10),
                            child: child,
                          );
                        },
                        itemBuilder: (context, index) {
                          final symbol = active.symbols[index];
                          return Column(
                            key: ValueKey('${active.id}::$symbol'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              StockPriceTile(
                                symbol: symbol,
                                marketFeed: marketFeed,
                                onTap: () => BuySellTicketScreen.open(
                                  context,
                                  initialSymbol: symbol,
                                ),
                                leading: ReorderableDragStartListener(
                                  index: index,
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      vertical: 6,
                                      horizontal: 2,
                                    ),
                                    child: Icon(
                                      Icons.drag_indicator_rounded,
                                      color: AppColors.textMuted,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                trailing: IconButton(
                                  tooltip: 'Remove $symbol',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: AppColors.textMuted,
                                  ),
                                  onPressed: () {
                                    watchlistCtrl.removeStock(
                                      active.id,
                                      symbol,
                                    );
                                    ScaffoldMessenger.of(context)
                                      ..clearSnackBars()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Removed $symbol from ${active.name}',
                                          ),
                                          action: SnackBarAction(
                                            label: 'Undo',
                                            onPressed: () =>
                                                watchlistCtrl.addStock(
                                                  active.id,
                                                  symbol,
                                                ),
                                          ),
                                        ),
                                      );
                                  },
                                ),
                              ),
                              const Divider(),
                            ],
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

class _WatchlistTabsBar extends StatelessWidget {
  const _WatchlistTabsBar({
    required this.watchlists,
    required this.activeId,
    required this.onSelect,
    required this.onCreate,
  });

  final List<Watchlist> watchlists;
  final String activeId;
  final ValueChanged<String> onSelect;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: watchlists.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == watchlists.length) {
            return ActionChip(
              avatar: const Icon(
                Icons.add_rounded,
                size: 16,
                color: AppColors.accent,
              ),
              label: const Text('New'),
              labelStyle: const TextStyle(
                color: AppColors.accent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              backgroundColor: AppColors.surface,
              side: const BorderSide(color: AppColors.border),
              onPressed: onCreate,
            );
          }

          final wl = watchlists[index];
          final selected = wl.id == activeId;
          return ChoiceChip(
            label: Text('${wl.name} (${wl.symbols.length})'),
            selected: selected,
            onSelected: (_) => onSelect(wl.id),
            selectedColor: AppColors.accent.withValues(alpha: 0.18),
            backgroundColor: AppColors.surface,
            labelStyle: TextStyle(
              color: selected ? AppColors.accent : AppColors.textSecondary,
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
            side: BorderSide(
              color: selected ? AppColors.accent : AppColors.border,
            ),
          );
        },
      ),
    );
  }
}

class _ActiveWatchlistToolbar extends StatelessWidget {
  const _ActiveWatchlistToolbar({
    required this.watchlist,
    required this.onAddStocks,
    required this.onRename,
    required this.onDelete,
  });

  final Watchlist watchlist;
  final VoidCallback onAddStocks;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 6),
      color: AppColors.surface,
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${watchlist.symbols.length}/${StockCatalog.all.length} stocks • Drag handle to reorder',
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: onAddStocks,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add Stocks'),
          ),
          PopupMenuButton<String>(
            tooltip: 'Watchlist options',
            color: AppColors.surfaceElevated,
            onSelected: (value) {
              if (value == 'rename') onRename();
              if (value == 'delete') onDelete();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'rename',
                child: Row(
                  children: [
                    Icon(Icons.edit_rounded, size: 18),
                    SizedBox(width: 10),
                    Text('Rename watchlist'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppColors.loss,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Delete watchlist',
                      style: TextStyle(color: AppColors.loss),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyWatchlistState extends StatelessWidget {
  const _EmptyWatchlistState({
    required this.watchlistName,
    required this.onAddStocks,
  });

  final String watchlistName;
  final VoidCallback onAddStocks;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.bookmark_border_rounded,
              size: 48,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              '"$watchlistName" is empty',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Add stocks from the 10 available NSE tickers to track live prices.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onAddStocks,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Stocks'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoWatchlistsEmptyState extends StatelessWidget {
  const _NoWatchlistsEmptyState({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.view_list_rounded,
              size: 48,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 12),
            const Text(
              'No watchlists yet',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Create a watchlist to organize and monitor your favorite stocks.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create Watchlist'),
            ),
          ],
        ),
      ),
    );
  }
}
