import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app_flutter/models/order.dart';
import 'package:trading_app_flutter/services/market_feed_service.dart';
import 'package:trading_app_flutter/services/storage_service.dart';
import 'package:trading_app_flutter/state/live_holdings_coordinator.dart';
import 'package:trading_app_flutter/state/portfolio_controller.dart';
import 'package:trading_app_flutter/state/watchlist_controller.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WatchlistController & persistence', () {
    test('creates, renames, reorders, removes, and restores across restarts', () async {
      final storage1 = await StorageService.create();
      final ctrl1 = WatchlistController(storage1);
      addTearDown(ctrl1.dispose);

      expect(ctrl1.watchlists.length, 2);
      final custom = ctrl1.createWatchlist('Tech Focus');
      expect(ctrl1.activeWatchlist?.id, custom.id);

      ctrl1.addStock(custom.id, 'TCS');
      ctrl1.addStock(custom.id, 'INFY');
      ctrl1.addStock(custom.id, 'RELIANCE');
      // Move index 2 (RELIANCE) to index 0.
      ctrl1.reorderStock(custom.id, 2, 0);
      expect(ctrl1.activeWatchlist?.symbols, ['RELIANCE', 'TCS', 'INFY']);

      ctrl1.removeStock(custom.id, 'TCS');
      ctrl1.renameWatchlist(custom.id, 'Large Caps');
      expect(ctrl1.validateName('Large Caps'), isNotNull);
      expect(ctrl1.validateName('   '), isNotNull);

      // Wait briefly for unawaited SharedPreferences writes to complete.
      await Future<void>.delayed(Duration.zero);

      // Simulate fresh app launch with same StorageService.
      final storage2 = await StorageService.create();
      final ctrl2 = WatchlistController(storage2);
      addTearDown(ctrl2.dispose);

      expect(ctrl2.watchlists.length, 3);
      expect(ctrl2.activeWatchlist?.name, 'Large Caps');
      expect(ctrl2.activeWatchlist?.symbols, ['RELIANCE', 'INFY']);

      ctrl2.deleteWatchlist(custom.id);
      expect(ctrl2.watchlists.length, 2);
    });
  });

  group('PortfolioController & LiveHoldingsCoordinator', () {
    test('validates invalid quantities, balance, and held quantity', () async {
      final storage = await StorageService.create();
      final feed = MarketFeedService(autoStart: false);
      final portfolio = PortfolioController(storage: storage, marketFeed: feed);
      addTearDown(() {
        portfolio.dispose();
        feed.dispose();
      });

      final ltp = feed.currentQuote('RELIANCE').ltp;
      expect(
        portfolio
            .validateOrder(
              symbol: 'RELIANCE',
              side: OrderSide.buy,
              rawQuantity: '0',
              currentLtp: ltp,
            )
            .isValid,
        isFalse,
      );
      expect(
        portfolio
            .validateOrder(
              symbol: 'RELIANCE',
              side: OrderSide.buy,
              rawQuantity: '-5',
              currentLtp: ltp,
            )
            .isValid,
        isFalse,
      );
      expect(
        portfolio
            .validateOrder(
              symbol: 'RELIANCE',
              side: OrderSide.buy,
              rawQuantity: '1.5',
              currentLtp: ltp,
            )
            .isValid,
        isFalse,
      );
      expect(
        portfolio
            .validateOrder(
              symbol: 'RELIANCE',
              side: OrderSide.buy,
              rawQuantity: '10000',
              currentLtp: ltp,
            )
            .isValid,
        isFalse,
      );
      expect(
        portfolio
            .validateOrder(
              symbol: 'RELIANCE',
              side: OrderSide.sell,
              rawQuantity: '1',
              currentLtp: ltp,
            )
            .isValid,
        isFalse,
      );
    });

    test('executes buy/sell at live LTP, updates avgCost, and persists', () async {
      final storage = await StorageService.create();
      final feed = MarketFeedService(autoStart: false);
      final portfolio = PortfolioController(storage: storage, marketFeed: feed);
      addTearDown(() {
        portfolio.dispose();
        feed.dispose();
      });

      feed.applyPrice('ITC', Decimal.parse('500.10'));
      final buy1 = portfolio.placeOrder(
        symbol: 'ITC',
        side: OrderSide.buy,
        rawQuantity: '10',
      );
      expect(buy1.success, isTrue);
      expect(buy1.order!.totalValue, Decimal.parse('5001.00'));
      expect(portfolio.walletBalance, Decimal.parse('994999.00'));
      expect(portfolio.heldQuantity('ITC'), 10);

      // Buy 10 more at a different price -> avgCost updates accurately.
      feed.applyPrice('ITC', Decimal.parse('520.20'));
      final buy2 = portfolio.placeOrder(
        symbol: 'ITC',
        side: OrderSide.buy,
        rawQuantity: '10',
      );
      expect(buy2.success, isTrue);
      final holding = portfolio.holdingFor('ITC')!;
      expect(holding.quantity, 20);
      expect(holding.totalInvested, Decimal.parse('10203.00'));
      expect(holding.avgCost, Decimal.parse('510.15'));

      // Partial sell reduces qty and credits wallet.
      feed.applyPrice('ITC', Decimal.parse('530.00'));
      final sell1 = portfolio.placeOrder(
        symbol: 'ITC',
        side: OrderSide.sell,
        rawQuantity: '15',
      );
      expect(sell1.success, isTrue);
      expect(portfolio.heldQuantity('ITC'), 5);

      // Wait for persistence, then reload in a new controller.
      await Future<void>.delayed(Duration.zero);
      final storage2 = await StorageService.create();
      final portfolio2 = PortfolioController(storage: storage2, marketFeed: feed);
      addTearDown(portfolio2.dispose);

      expect(portfolio2.heldQuantity('ITC'), 5);
      expect(portfolio2.orders.length, 3);
      expect(portfolio2.walletBalance, portfolio.walletBalance);

      // Sell remaining 5 -> removes holding completely.
      final sell2 = portfolio2.placeOrder(
        symbol: 'ITC',
        side: OrderSide.sell,
        rawQuantity: '5',
      );
      expect(sell2.success, isTrue);
      expect(portfolio2.holdingFor('ITC'), isNull);
      expect(portfolio2.holdings, isEmpty);
    });

    test('LiveHoldingsCoordinator reorders by P&L and keeps exact sum', () async {
      final storage = await StorageService.create();
      final feed = MarketFeedService(autoStart: false);
      final portfolio = PortfolioController(storage: storage, marketFeed: feed);
      final coordinator = LiveHoldingsCoordinator(
        portfolio: portfolio,
        marketFeed: feed,
      );
      addTearDown(() {
        coordinator.dispose();
        portfolio.dispose();
        feed.dispose();
      });

      feed.applyPrice('TCS', Decimal.parse('4000.00'));
      feed.applyPrice('INFY', Decimal.parse('1800.00'));
      portfolio.placeOrder(symbol: 'TCS', side: OrderSide.buy, rawQuantity: '5');
      portfolio.placeOrder(symbol: 'INFY', side: OrderSide.buy, rawQuantity: '10');

      // Move TCS up (+500) and INFY down (-200): TCS should lead P&L desc.
      feed.applyPrice('TCS', Decimal.parse('4100.00'));
      feed.applyPrice('INFY', Decimal.parse('1780.00'));
      expect(coordinator.orderedSymbols.value, ['TCS', 'INFY']);

      // Now flip: TCS drops into loss (-1000) and INFY surges (+2000).
      feed.applyPrice('TCS', Decimal.parse('3800.00'));
      feed.applyPrice('INFY', Decimal.parse('2000.00'));
      expect(coordinator.orderedSymbols.value, ['INFY', 'TCS']);

      // Verify aggregate invariant: sum of rows == summary.
      final tcsHolding = portfolio.holdingFor('TCS')!;
      final infyHolding = portfolio.holdingFor('INFY')!;
      final expectedInvested =
          tcsHolding.totalInvested + infyHolding.totalInvested;
      final expectedValue =
          tcsHolding.currentValueAt(Decimal.parse('3800.00')) +
          infyHolding.currentValueAt(Decimal.parse('2000.00'));
      final expectedPnl = expectedValue - expectedInvested;

      expect(coordinator.summary.value.totalInvested, expectedInvested);
      expect(coordinator.summary.value.currentValue, expectedValue);
      expect(coordinator.summary.value.totalPnl, expectedPnl);
    });
  });
}
