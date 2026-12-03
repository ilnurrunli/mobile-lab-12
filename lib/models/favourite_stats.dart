/// Numbers about the favourites, computed by SQLite (GROUP BY, AVG), not Dart.
class FavouriteStats {
  const FavouriteStats({required this.perNationality, required this.averageAge});

  /// Most common nationality first.
  final List<({String nat, int count})> perNationality;

  /// `null` when there are no favourites (AVG of no rows is NULL).
  final double? averageAge;

  static const empty = FavouriteStats(perNationality: [], averageAge: null);
}
