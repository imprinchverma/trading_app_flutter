import 'package:decimal/decimal.dart';

/// Metadata for a stock available in the app.
class StockInfo {
  const StockInfo({
    required this.symbol,
    required this.companyName,
    required this.sector,
    required this.startingPrice,
  });

  final String symbol;
  final String companyName;
  final String sector;
  final Decimal startingPrice;
}

/// The 10 NSE stocks used across the entire trading app.
class StockCatalog {
  StockCatalog._();

  static final List<StockInfo> all = [
    StockInfo(
      symbol: 'RELIANCE',
      companyName: 'Reliance Industries Ltd',
      sector: 'Energy & Retail',
      startingPrice: Decimal.parse('2945.50'),
    ),
    StockInfo(
      symbol: 'TCS',
      companyName: 'Tata Consultancy Services',
      sector: 'IT Services',
      startingPrice: Decimal.parse('4128.75'),
    ),
    StockInfo(
      symbol: 'INFY',
      companyName: 'Infosys Ltd',
      sector: 'IT Services',
      startingPrice: Decimal.parse('1876.40'),
    ),
    StockInfo(
      symbol: 'HDFCBANK',
      companyName: 'HDFC Bank Ltd',
      sector: 'Banking',
      startingPrice: Decimal.parse('1684.25'),
    ),
    StockInfo(
      symbol: 'ICICIBANK',
      companyName: 'ICICI Bank Ltd',
      sector: 'Banking',
      startingPrice: Decimal.parse('1262.80'),
    ),
    StockInfo(
      symbol: 'SBIN',
      companyName: 'State Bank of India',
      sector: 'Banking',
      startingPrice: Decimal.parse('814.60'),
    ),
    StockInfo(
      symbol: 'ITC',
      companyName: 'ITC Ltd',
      sector: 'FMCG',
      startingPrice: Decimal.parse('492.35'),
    ),
    StockInfo(
      symbol: 'LT',
      companyName: 'Larsen & Toubro Ltd',
      sector: 'Infrastructure',
      startingPrice: Decimal.parse('3640.90'),
    ),
    StockInfo(
      symbol: 'BHARTIARTL',
      companyName: 'Bharti Airtel Ltd',
      sector: 'Telecom',
      startingPrice: Decimal.parse('1588.15'),
    ),
    StockInfo(
      symbol: 'AXISBANK',
      companyName: 'Axis Bank Ltd',
      sector: 'Banking',
      startingPrice: Decimal.parse('1174.55'),
    ),
  ];

  static final Map<String, StockInfo> bySymbol = {
    for (final stock in all) stock.symbol: stock,
  };

  static final List<String> symbols = [
    for (final stock in all) stock.symbol,
  ];

  static StockInfo? find(String symbol) => bySymbol[symbol];
}
