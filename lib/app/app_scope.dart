import 'package:flutter/widgets.dart';

import '../services/market_feed_service.dart';
import '../state/live_holdings_coordinator.dart';
import '../state/portfolio_controller.dart';
import '../state/watchlist_controller.dart';

/// Holds app-wide services and controllers for clean widget tree access.
class AppDependencies {
  const AppDependencies({
    required this.marketFeed,
    required this.watchlists,
    required this.portfolio,
    required this.holdingsCoordinator,
  });

  final MarketFeedService marketFeed;
  final WatchlistController watchlists;
  final PortfolioController portfolio;
  final LiveHoldingsCoordinator holdingsCoordinator;
}

/// InheritedWidget providing [AppDependencies] to descendants.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.dependencies,
    required super.child,
  });

  final AppDependencies dependencies;

  static AppDependencies of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!.dependencies;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) {
    return dependencies != oldWidget.dependencies;
  }
}
