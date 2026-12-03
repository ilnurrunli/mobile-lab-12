import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sqflite/sqflite.dart' show DatabaseException;

import '../data/favourites_db.dart';
import '../data/people_api.dart';
import '../models/person.dart';
import '../data/settings_store.dart';
import 'people_state.dart';

export 'people_state.dart';

class PeopleCubit extends Cubit<PeopleState> {
  PeopleCubit(this._api, this._settings, [this._cache]) : super(const PeopleLoading());
  final PeopleApi _api;
  final SettingsStore _settings;

  /// Where the last list from the network is kept for offline use.
  final FavouritesDb? _cache;

  /// seed + page size + nationalities the current list was loaded with.
  String? _loadedWith;

  /// Bumped by every load, so an older answer that arrives late is ignored.
  int _generation = 0;

  String get _currentQuery =>
      '${_settings.seed}|${_settings.pageSize}|${_settings.nationalities.join(',')}';

  /// Loads page 1 with the seed, page size and nationalities the phone remembers.
  /// Retry calls this too: the stored seed has not changed, so it asks for
  /// the same people again.
  Future<void> load() async {
    final generation = ++_generation;
    _loadedWith = _currentQuery;
    emit(const PeopleLoading());
    try {
      final page = await _api.getPeople(
        seed: _settings.seed,
        results: _settings.pageSize,
        nats: _settings.nationalities,
      );
      if (isClosed || generation != _generation) return;
      emit(PeopleLoaded(page.people, seed: page.seed, page: page.page));
      await _saveOfflineCopy(page.people);
    } on ApiException catch (e) {
      if (isClosed || generation != _generation) return;
      final cached = await _readOfflineCopy();
      if (isClosed || generation != _generation) return;
      emit(cached.isEmpty
          ? PeopleError(e.message)
          : PeopleLoaded(cached, seed: _settings.seed, page: 0, offline: true));
    }
  }

  Future<void> _saveOfflineCopy(List<Person> people) async {
    try {
      await _cache?.saveCachedPeople(people);
    } on DatabaseException {
      // The offline copy is a bonus; the list on screen is already fine.
    }
  }

  Future<List<Person>> _readOfflineCopy() async {
    try {
      return await _cache?.cachedPeople() ?? const [];
    } on DatabaseException {
      return const [];
    }
  }

  /// Pull to refresh: a new seed means a new set of people. The seed is saved,
  /// so the new list is also the one that comes back after a restart.
  Future<void> refresh() async {
    await _settings.setSeed(SettingsStore.newSeed());
    await load();
  }

  /// Called whenever the settings change. Reloads only if something the list
  /// depends on changed (not for the theme).
  Future<void> onSettingsChanged() async {
    if (_currentQuery != _loadedWith) await load();
  }

  Future<void> loadMore() async {
    final current = state;
    if (current is! PeopleLoaded || current.loadingMore || current.offline) return;
    final generation = _generation;
    emit(PeopleLoaded(current.people, seed: current.seed, page: current.page, loadingMore: true));
    try {
      final next = await _api.getPeople(
        seed: current.seed,
        page: current.page + 1,
        results: _settings.pageSize,
        nats: _settings.nationalities,
      );
      if (isClosed || generation != _generation) return;
      final people = [...current.people, ...next.people];
      emit(PeopleLoaded(people, seed: current.seed, page: next.page));
      await _saveOfflineCopy(people);
    } on ApiException catch (e) {
      if (!isClosed && generation == _generation) {
        emit(PeopleLoaded(current.people,
            seed: current.seed, page: current.page, loadMoreError: e.message));
      }
    }
  }
}
