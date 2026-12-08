/// User-managed watchlist of stock symbols in display order.
class Watchlist {
  const Watchlist({
    required this.id,
    required this.name,
    required this.symbols,
  });

  final String id;
  final String name;
  final List<String> symbols;

  Watchlist copyWith({
    String? id,
    String? name,
    List<String>? symbols,
  }) {
    return Watchlist(
      id: id ?? this.id,
      name: name ?? this.name,
      symbols: symbols ?? List<String>.unmodifiable(this.symbols),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'symbols': symbols,
    };
  }

  factory Watchlist.fromJson(Map<String, dynamic> json) {
    final rawSymbols = json['symbols'] as List<dynamic>? ?? const [];
    return Watchlist(
      id: json['id'] as String,
      name: json['name'] as String,
      symbols: List<String>.unmodifiable(
        rawSymbols.whereType<String>(),
      ),
    );
  }
}
