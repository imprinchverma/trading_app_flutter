import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app_flutter/core/constants/stock_catalog.dart';
import 'package:trading_app_flutter/core/utils/money_utils.dart';
import 'package:trading_app_flutter/models/stock_quote.dart';
import 'package:trading_app_flutter/services/market_feed_service.dart';

void main() {
  group('MoneyUtils exact Decimal math', () {
    test('avoids IEEE-754 floating point drift', () {
      final a = Decimal.parse('0.10');
      final b = Decimal.parse('0.20');
      expect((a + b).toString(), '0.3');

      final price = Decimal.parse('2945.55');
      final qty = Decimal.fromInt(3);
      final total = MoneyUtils.round(price * qty, scale: 2);
      expect(total, Decimal.parse('8836.65'));
    });

    test('formats Indian numbering system accurately', () {
      expect(MoneyUtils.formatInr(Decimal.parse('492.35')), '₹492.35');
      expect(MoneyUtils.formatInr(Decimal.parse('1234.50')), '₹1,234.50');
      expect(MoneyUtils.formatInr(Decimal.parse('123456.78')), '₹1,23,456.78');
      expect(
        MoneyUtils.formatInr(Decimal.parse('1000000.00')),
        '₹10,00,000.00',
      );
      expect(
        MoneyUtils.formatInr(Decimal.parse('-2500.50'), showSign: true),
        '-₹2,500.50',
      );
      expect(
        MoneyUtils.formatInr(Decimal.parse('2500.50'), showSign: true),
        '+₹2,500.50',
      );
    });

    test('percentOf handles zero denominator safely', () {
      expect(
        MoneyUtils.percentOf(Decimal.parse('100'), Decimal.zero),
        Decimal.zero,
      );
      expect(
        MoneyUtils.percentOf(Decimal.parse('50.00'), Decimal.parse('2000.00')),
        Decimal.parse('2.5'),
      );
    });
  });

  group('MarketFeedService', () {
    test('exposes all 10 required stocks', () {
      expect(StockCatalog.symbols, [
        'RELIANCE',
        'TCS',
        'INFY',
        'HDFCBANK',
        'ICICIBANK',
        'SBIN',
        'ITC',
        'LT',
        'BHARTIARTL',
        'AXISBANK',
      ]);

      final feed = MarketFeedService(autoStart: false);
      addTearDown(feed.dispose);

      for (final symbol in StockCatalog.symbols) {
        expect(feed.currentQuote(symbol).symbol, symbol);
      }
    });

    test('notifies only the ticked stock listener', () {
      final feed = MarketFeedService(autoStart: false);
      addTearDown(feed.dispose);

      var relianceUpdates = 0;
      var tcsUpdates = 0;
      feed.quoteListenable('RELIANCE').addListener(() => relianceUpdates++);
      feed.quoteListenable('TCS').addListener(() => tcsUpdates++);

      feed.applyPrice('RELIANCE', Decimal.parse('3000.00'));
      expect(relianceUpdates, 1);
      expect(tcsUpdates, 0);
      expect(
        feed.currentQuote('RELIANCE').tickDirection,
        TickDirection.up,
      );

      feed.applyPrice('RELIANCE', Decimal.parse('2990.00'));
      expect(relianceUpdates, 2);
      expect(tcsUpdates, 0);
      expect(
        feed.currentQuote('RELIANCE').tickDirection,
        TickDirection.down,
      );
    });

    test('supports stress tick rates without errors', () async {
      final feed = MarketFeedService(
        initialTicksPerSecondPerStock: 6.0,
        autoStart: true,
      );
      addTearDown(feed.dispose);

      expect(feed.configuredTotalTicksPerSecond, 60.0);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      final totalSeq = StockCatalog.symbols.fold<int>(
        0,
        (sum, sym) => sum + feed.currentQuote(sym).tickSequence,
      );
      expect(totalSeq, greaterThan(0));
    });
  });
}
