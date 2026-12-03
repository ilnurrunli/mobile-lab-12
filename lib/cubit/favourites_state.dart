import '../models/favourite_stats.dart';
import '../models/person.dart';

sealed class FavouritesState {
  const FavouritesState();
}

final class FavouritesLoading extends FavouritesState {
  const FavouritesLoading();
}

final class FavouritesError extends FavouritesState {
  const FavouritesError(this.message);
  final String message;
}

final class FavouritesLoaded extends FavouritesState {
  FavouritesLoaded({
    required this.people,
    required this.all,
    required this.count,
    this.query = '',
    this.stats = FavouriteStats.empty,
    this.recentSearches = const [],
  }) : uuids = {for (final p in all) p.uuid};

  /// What the favourites screen shows: every favourite, or the search result.
  final List<Person> people;

  /// Every favourite, newest first (for stars and notes everywhere).
  final List<Person> all;

  /// uuids of every favourite, so a star can ask "is this one saved?" quickly.
  final Set<String> uuids;

  /// `SELECT COUNT(*)` from the database.
  final int count;

  final String query;

  /// Per nationality and average age, from SQL (stretch goal 2).
  final FavouriteStats stats;

  /// Last five searches from shared_preferences, newest first (stretch goal 3).
  final List<String> recentSearches;

  bool isFavourite(String uuid) => uuids.contains(uuid);

  String? noteFor(String uuid) {
    for (final p in all) {
      if (p.uuid == uuid) return p.note;
    }
    return null;
  }

  /// The same state without one person; used to remove a swiped row at once.
  FavouritesLoaded without(String uuid) => FavouritesLoaded(
        people: people.where((p) => p.uuid != uuid).toList(),
        all: all.where((p) => p.uuid != uuid).toList(),
        count: count - 1,
        query: query,
        stats: stats,
        recentSearches: recentSearches,
      );
}
