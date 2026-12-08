import 'package:flutter/material.dart';

import '../services/market_feed_service.dart';
import '../services/storage_service.dart';
import '../state/live_holdings_coordinator.dart';
import '../state/portfolio_controller.dart';
import '../state/watchlist_controller.dart';
import 'app_scope.dart';
import 'app_theme.dart';
import 'home_shell.dart';

/// Root application widget wiring services, controllers, and theme.
class TradingApp extends StatefulWidget {
  const TradingApp({
    super.key,
    required this.storage,
    this.marketFeed,
    this.autoStartFeed = true,
  });

  final StorageService storage;
  final MarketFeedService? marketFeed;
  final bool autoStartFeed;

  @override
  State<TradingApp> createState() => _TradingAppState();
}

class _TradingAppState extends State<TradingApp> {
  late final MarketFeedService _marketFeed;
  late final bool _ownsMarketFeed;
  late final WatchlistController _watchlists;
  late final PortfolioController _portfolio;
  late final LiveHoldingsCoordinator _holdingsCoordinator;
  late final AppDependencies _dependencies;

  @override
  void initState() {
    super.initState();
    _ownsMarketFeed = widget.marketFeed == null;
    _marketFeed =
        widget.marketFeed ?? MarketFeedService(autoStart: widget.autoStartFeed);
    _watchlists = WatchlistController(widget.storage);
    _portfolio = PortfolioController(
      storage: widget.storage,
      marketFeed: _marketFeed,
    );
    _holdingsCoordinator = LiveHoldingsCoordinator(
      portfolio: _portfolio,
      marketFeed: _marketFeed,
    );
    _dependencies = AppDependencies(
      marketFeed: _marketFeed,
      watchlists: _watchlists,
      portfolio: _portfolio,
      holdingsCoordinator: _holdingsCoordinator,
    );
  }

  @override
  void dispose() {
    _holdingsCoordinator.dispose();
    _portfolio.dispose();
    _watchlists.dispose();
    if (_ownsMarketFeed) {
      _marketFeed.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      dependencies: _dependencies,
      child: MaterialApp(
        title: '021 Trading',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        home: const HomeShell(),
      ),
    );
  }
}
