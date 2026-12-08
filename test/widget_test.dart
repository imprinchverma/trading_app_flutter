import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app_flutter/app/app.dart';
import 'package:trading_app_flutter/services/market_feed_service.dart';
import 'package:trading_app_flutter/services/storage_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Watchlist live updates, identical price across watchlists, and stop listening on remove',
    (tester) async {
      final storage = await StorageService.create();
      final feed = MarketFeedService(autoStart: false);
      addTearDown(feed.dispose);

      await tester.pumpWidget(
        TradingApp(storage: storage, marketFeed: feed, autoStartFeed: false),
      );

      // Default watchlist 'Core Picks' contains HDFCBANK.
      expect(find.text('HDFCBANK'), findsOneWidget);
      expect(feed.hasListenersFor('HDFCBANK'), isTrue);
      expect(feed.hasListenersFor('RELIANCE'), isTrue);

      // Update HDFCBANK live price and verify it renders in Core Picks.
      feed.applyPrice('HDFCBANK', Decimal.parse('1710.50'));
      await tester.pump();
      expect(find.text('₹1,710.50'), findsOneWidget);

      // Switch to second watchlist 'Banking & Infra' which also contains HDFCBANK.
      await tester.tap(find.text('Banking & Infra (5)'));
      await tester.pumpAndSettle();
      expect(find.text('₹1,710.50'), findsOneWidget);

      // Remove RELIANCE from Core Picks and verify it stops receiving updates.
      await tester.tap(find.text('Core Picks (5)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Remove RELIANCE'));
      await tester.pumpAndSettle();
      expect(find.text('RELIANCE'), findsNothing);
      expect(feed.hasListenersFor('RELIANCE'), isFalse);
    },
  );

  testWidgets(
    'Tapping watchlist row opens Buy/Sell ticket pre-filled, validates, executes order, and updates Holdings',
    (tester) async {
      final storage = await StorageService.create();
      final feed = MarketFeedService(autoStart: false);
      addTearDown(feed.dispose);

      await tester.pumpWidget(
        TradingApp(storage: storage, marketFeed: feed, autoStartFeed: false),
      );

      // Tap TCS row to open Buy/Sell Ticket pre-filled with TCS.
      await tester.tap(find.text('TCS'));
      await tester.pumpAndSettle();
      expect(find.text('Order Ticket'), findsOneWidget);
      expect(find.text('BUY TCS'), findsOneWidget);

      // Invalid fractional quantity shows inline error and blocks submit.
      await tester.enterText(find.byType(TextField), '1.5');
      await tester.pump();
      expect(
        find.text('Quantity must be a whole number (no fractions)'),
        findsOneWidget,
      );
      final submitButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'BUY TCS'),
      );
      expect(submitButton.onPressed, isNull);

      // Valid quantity updates projected order value when LTP ticks.
      await tester.enterText(find.byType(TextField), '2');
      await tester.pump();
      feed.applyPrice('TCS', Decimal.parse('4200.00'));
      await tester.pump();
      expect(find.text('₹8,400.00'), findsOneWidget);

      // Execute Buy order and navigate to Order Confirmation.
      await tester.tap(find.widgetWithText(FilledButton, 'BUY TCS'));
      await tester.pumpAndSettle();
      expect(find.text('Order Confirmation'), findsOneWidget);
      expect(find.text('Buy Order Executed'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Done'));
      await tester.pumpAndSettle();

      // Navigate to Holdings tab and verify TCS position + live P&L update.
      await tester.tap(find.text('Holdings'));
      await tester.pumpAndSettle();
      expect(find.text('TCS'), findsOneWidget);
      expect(find.text('2 qty'), findsOneWidget);

      // Tick TCS up by ₹100 -> ₹200.00 profit!
      feed.applyPrice('TCS', Decimal.parse('4300.00'));
      await tester.pump();
      expect(find.textContaining('+₹200.00'), findsWidgets);
    },
  );

  testWidgets(
    'Market tab reflects latest prices after navigating away and returning',
    (tester) async {
      final storage = await StorageService.create();
      final feed = MarketFeedService(autoStart: false);
      addTearDown(feed.dispose);

      await tester.pumpWidget(
        TradingApp(storage: storage, marketFeed: feed, autoStartFeed: false),
      );

      // Go to Market tab.
      await tester.tap(find.text('Market'));
      await tester.pumpAndSettle();
      expect(find.text('Live Market'), findsOneWidget);
      expect(find.text('RELIANCE'), findsOneWidget);

      // Navigate away to Orders tab while feed ticks RELIANCE.
      await tester.tap(find.text('Orders'));
      await tester.pumpAndSettle();
      feed.applyPrice('RELIANCE', Decimal.parse('3050.25'));

      // Return to Market tab: updated price is visible immediately.
      await tester.tap(find.text('Market'));
      await tester.pumpAndSettle();
      expect(find.text('₹3,050.25'), findsOneWidget);
    },
  );
}
