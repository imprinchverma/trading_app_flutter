import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/constants/stock_catalog.dart';
import '../models/watchlist.dart';
import '../services/storage_service.dart';

/// Manages multiple user watchlists with automatic persistence.
class WatchlistController extends ChangeNotifier {
  WatchlistController(this._storage) {
    _loadInitial();
  }

  final StorageService _storage;
  final List<Watchlist> _watchlists = [];
  String? _activeWatchlistId;
  int _idCounter = 1;

  List<Watchlist> get watchlists => List.unmodifiable(_watchlists);

  String? get activeWatchlistId => _activeWatchlistId;

  Watchlist? get activeWatchlist {
    if (_watchlists.isEmpty) return null;
    for (final w in _watchlists) {
      if (w.id == _activeWatchlistId) return w;
    }
    return _watchlists.first;
  }

  void _loadInitial() {
    final saved = _storage.loadWatchlists();
    if (saved == null) {
      _watchlists.addAll([
        const Watchlist(
          id: 'wl_1',
          name: 'Core Picks',
          symbols: ['RELIANCE', 'TCS', 'INFY', 'HDFCBANK', 'ICICIBANK'],
        ),
        const Watchlist(
          id: 'wl_2',
          name: 'Banking & Infra',
          symbols: ['HDFCBANK', 'SBIN', 'AXISBANK', 'LT', 'BHARTIARTL'],
        ),
      ]);
      _activeWatchlistId = _watchlists.first.id;
      unawaited(_storage.saveWatchlists(_watchlists));
      unawaited(_storage.saveActiveWatchlistId(_activeWatchlistId));
    } else {
      // Filter out any unrecognized symbols just in case.
      final validSymbols = StockCatalog.bySymbol.keys.toSet();
      for (final wl in saved) {
        _watchlists.add(
          wl.copyWith(
            symbols: wl.symbols.where(validSymbols.contains).toList(),
          ),
        );
      }
      final savedActive = _storage.loadActiveWatchlistId();
      if (_watchlists.any((w) => w.id == savedActive)) {
        _activeWatchlistId = savedActive;
      } else if (_watchlists.isNotEmpty) {
        _activeWatchlistId = _watchlists.first.id;
      }
    }
    _idCounter = _watchlists.length + 1;
  }

  void selectWatchlist(String id) {
    if (_activeWatchlistId == id) return;
    if (!_watchlists.any((w) => w.id == id)) return;
    _activeWatchlistId = id;
    notifyListeners();
    unawaited(_storage.saveActiveWatchlistId(id));
  }

  /// Validates a watchlist name for create or rename.
  String? validateName(String rawName, {String? excludingId}) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      return 'Watchlist name cannot be empty';
    }
    if (trimmed.length > 24) {
      return 'Watchlist name must be 24 characters or fewer';
    }
    final duplicate = _watchlists.any(
      (w) =>
          w.id != excludingId &&
          w.name.toLowerCase() == trimmed.toLowerCase(),
    );
    if (duplicate) {
      return 'A watchlist named "$trimmed" already exists';
    }
    return null;
  }

  /// Creates a new watchlist and makes it active.
  Watchlist createWatchlist(String rawName) {
    final error = validateName(rawName);
    if (error != null) {
      throw ArgumentError(error);
    }
    final trimmed = rawName.trim();
    final id = 'wl_${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}';
    final created = Watchlist(id: id, name: trimmed, symbols: const []);
    _watchlists.add(created);
    _activeWatchlistId = created.id;
    notifyListeners();
    _persistWatchlists();
    unawaited(_storage.saveActiveWatchlistId(_activeWatchlistId));
    return created;
  }

  /// Renames an existing watchlist.
  void renameWatchlist(String id, String rawName) {
    final error = validateName(rawName, excludingId: id);
    if (error != null) {
      throw ArgumentError(error);
    }
    final idx = _watchlists.indexWhere((w) => w.id == id);
    if (idx == -1) return;
    _watchlists[idx] = _watchlists[idx].copyWith(name: rawName.trim());
    notifyListeners();
    _persistWatchlists();
  }

  /// Deletes a watchlist and selects a neighbor if needed.
  void deleteWatchlist(String id) {
    final idx = _watchlists.indexWhere((w) => w.id == id);
    if (idx == -1) return;
    _watchlists.removeAt(idx);
    if (_activeWatchlistId == id) {
      if (_watchlists.isEmpty) {
        _activeWatchlistId = null;
      } else {
        final nextIdx = idx.clamp(0, _watchlists.length - 1);
        _activeWatchlistId = _watchlists[nextIdx].id;
      }
      unawaited(_storage.saveActiveWatchlistId(_activeWatchlistId));
    }
    notifyListeners();
    _persistWatchlists();
  }

  /// Adds [symbol] to [watchlistId] if not already present.
  void addStock(String watchlistId, String symbol) {
    if (!StockCatalog.bySymbol.containsKey(symbol)) return;
    final idx = _watchlists.indexWhere((w) => w.id == watchlistId);
    if (idx == -1) return;
    final current = _watchlists[idx];
    if (current.symbols.contains(symbol)) return;
    _watchlists[idx] = current.copyWith(
      symbols: [...current.symbols, symbol],
    );
    notifyListeners();
    _persistWatchlists();
  }

  /// Removes [symbol] from [watchlistId].
  void removeStock(String watchlistId, String symbol) {
    final idx = _watchlists.indexWhere((w) => w.id == watchlistId);
    if (idx == -1) return;
    final current = _watchlists[idx];
    if (!current.symbols.contains(symbol)) return;
    _watchlists[idx] = current.copyWith(
      symbols: current.symbols.where((s) => s != symbol).toList(),
    );
    notifyListeners();
    _persistWatchlists();
  }

  /// Reorders a stock inside [watchlistId] using Flutter's [ReorderableListView]
  /// semantics (`newIndex` is adjusted if greater than `oldIndex`).
  void reorderStock(String watchlistId, int oldIndex, int newIndex) {
    final idx = _watchlists.indexWhere((w) => w.id == watchlistId);
    if (idx == -1) return;
    final current = _watchlists[idx];
    if (oldIndex < 0 || oldIndex >= current.symbols.length) return;

    var targetIndex = newIndex;
    if (targetIndex > oldIndex) {
      targetIndex -= 1;
    }
    if (targetIndex < 0 ||
        targetIndex >= current.symbols.length ||
        targetIndex == oldIndex) {
      return;
    }

    final updated = List<String>.from(current.symbols);
    final moved = updated.removeAt(oldIndex);
    updated.insert(targetIndex, moved);
    _watchlists[idx] = current.copyWith(symbols: updated);
    notifyListeners();
    _persistWatchlists();
  }

  void _persistWatchlists() {
    unawaited(_storage.saveWatchlists(_watchlists));
  }
}
