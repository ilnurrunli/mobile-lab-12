import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/people_api.dart';
import '../data/settings_store.dart';
import 'people_state.dart';

export 'people_state.dart';

class PeopleCubit extends Cubit<PeopleState> {
  PeopleCubit(this._api, this._settings) : super(const PeopleLoading());
  final PeopleApi _api;
  final SettingsStore _settings;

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
    } on ApiException catch (e) {
      if (!isClosed && generation == _generation) emit(PeopleError(e.message));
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
    if (current is! PeopleLoaded || current.loadingMore) return;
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
      emit(PeopleLoaded([...current.people, ...next.people], seed: current.seed, page: next.page));
    } on ApiException catch (e) {
      if (!isClosed && generation == _generation) {
        emit(PeopleLoaded(current.people,
            seed: current.seed, page: current.page, loadMoreError: e.message));
      }
    }
  }
}
