# 021 Trading App (Flutter)

A simulated real-time equities trading application built in Flutter featuring multi-watchlist management, a configurable live market-data feed, market Buy/Sell order execution with exact decimal accounting, and live portfolio holdings with real-time P&L aggregation.

## Running the App

Ensure Flutter (stable channel) is installed and at least one device/emulator/browser is available:

```bash
flutter pub get
flutter run
```

No external backend, API keys, or environment setup is required. All market quotes are powered by an in-app mock market-data feed (`MarketFeedService`), and user state is persisted locally using `shared_preferences`.

### Running Tests & Static Analysis

```bash
flutter analyze
flutter test
```

## Features Implemented

### 1. Watchlist
- Create, rename, and delete multiple watchlists with name validation (empty & duplicate checks).
- Add stocks from a modal picker listing all 10 available NSE stocks (`RELIANCE`, `TCS`, `INFY`, `HDFCBANK`, `ICICIBANK`, `SBIN`, `ITC`, `LT`, `BHARTIARTL`, `AXISBANK`).
- Drag-to-reorder stocks via `ReorderableListView.builder` with stable `ValueKey`s so live price bindings stay locked to the right stock.
- Remove stocks from a watchlist (with instant listener detachment and Undo support).
- Full local persistence of watchlists, stock order, and active watchlist across app restarts.
- Tapping any row opens the Buy/Sell Ticket pre-filled with that stock.

### 2. Live Prices Mimic
- Single-source-of-truth `MarketFeedService` emitting continuous random-walk NSE ticks (`₹0.05` step size).
- Isolated `ValueNotifier<StockQuote>` per symbol so ticking one stock rebuilds only that stock's `LiveQuoteCell` (zero full-list rebuilds).
- Directional flash animation (green on tick up, red on tick down) with tabular figures (`FontFeature.tabularFigures()`) to prevent numeric jitter.
- Configurable tick rate via the **Feed Speed** sheet (Slow `0.5/s`, Normal `1/s`, Fast `3/s`, Stress `6/s` = `60 ticks/sec`, Extreme `12/s` = `120 ticks/sec`, custom slider, and Pause/Resume).

### 3. Buy/Sell Ticket & Order History
- Pre-fills the selected stock when launched from Watchlist, Market, or Holdings (with an in-ticket dropdown to switch stocks).
- Real-time LTP and projected order value (`quantity × LTP`) updating live as ticks arrive.
- Inline validation blocking empty, zero, negative, fractional quantities, insufficient wallet balance (Buy), and insufficient held shares (Sell).
- Executes market orders at the exact LTP at submission time, updates wallet balance (starting at `₹10,00,000.00`) and holdings, navigates to **Order Confirmation**, and persists wallet balance, holdings, and order history across restarts.

### 4. Holdings
- Displays held stocks with symbol, quantity, average cost, live LTP, current value, and live P&L (`₹` and `%`).
- Aggregate summary card at the top (`Total Invested`, `Current Value`, `Total P&L`) computed directly from the held rows so the summary always equals the exact sum of individual rows.
- Sortable by **P&L** (default descending), **Current Value**, and **Symbol**, dynamically reordering only when a tick actually changes rank order.
- Empty state when no holdings exist and tap-to-trade pre-fill on every row.

## Architecture & Decimal Precision

```
lib/
  app/            # AppScope DI, dark terminal theme, HomeShell navigation
  core/           # 10-stock catalog & exact Decimal/Rational INR math utilities
  models/         # StockQuote, Watchlist, Holding, TradeOrder
  services/       # MarketFeedService (isolated ValueNotifiers) & StorageService
  state/          # WatchlistController, PortfolioController, LiveHoldingsCoordinator
  features/       # Watchlist, Market, Trade (Ticket & Confirmation), Holdings, Orders
  widgets/        # Reusable LiveQuoteCell, StockPriceTile, TickRateSheet
```

- **Exact Money Math**: All prices, wallet balances, invested totals, order values, and P&L calculations use `Decimal` and `Rational` (`package:decimal`, `package:rational`) rather than IEEE-754 `double`, eliminating floating-point drift.
- **High-Frequency Rendering**: A single 60Hz pacing timer in `MarketFeedService` scales cleanly to `120+ ticks/sec` without timer proliferation, and per-symbol `ValueListenable` subscriptions keep widget rebuilds strictly localized.
