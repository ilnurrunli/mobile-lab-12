import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/settings_store.dart';

/// Immutable snapshot of what the settings screen shows.
///
/// No `==` override on purpose: every change emits a new state, even a reset
/// that ends with the same values (the seed still changed, so the list must
/// reload).
class Settings {
  const Settings({
    required this.darkMode,
    required this.pageSize,
    required this.nationalities,
  });

  final bool darkMode;
  final int pageSize;
  final List<String> nationalities;

  Settings copyWith({bool? darkMode, int? pageSize, List<String>? nationalities}) => Settings(
        darkMode: darkMode ?? this.darkMode,
        pageSize: pageSize ?? this.pageSize,
        nationalities: nationalities ?? this.nationalities,
      );
}

class SettingsCubit extends Cubit<Settings> {
  SettingsCubit(this._store) : super(_read(_store));
  final SettingsStore _store;

  static const pageSizes = [10, 20, 50];

  /// The nationalities randomuser.me 1.4 can generate.
  static const allNationalities = [
    'au', 'br', 'ca', 'ch', 'de', 'dk', 'es', 'fi', 'fr', 'gb', 'ie', //
    'in', 'ir', 'mx', 'nl', 'no', 'nz', 'rs', 'tr', 'ua', 'us',
  ];

  static Settings _read(SettingsStore store) => Settings(
        darkMode: store.darkMode,
        pageSize: store.pageSize,
        nationalities: List.unmodifiable(store.nationalities),
      );

  Future<void> setDarkMode(bool value) async {
    await _store.setDarkMode(value);
    emit(state.copyWith(darkMode: value));
  }

  Future<void> setPageSize(int value) async {
    await _store.setPageSize(value);
    emit(state.copyWith(pageSize: value));
  }

  Future<void> toggleNationality(String code) async {
    final next = state.nationalities.contains(code)
        ? state.nationalities.where((n) => n != code).toList()
        : [...state.nationalities, code];
    next.sort();
    await _store.setNationalities(next);
    emit(state.copyWith(nationalities: List.unmodifiable(next)));
  }

  Future<void> reset() async {
    await _store.reset();
    emit(_read(_store));
  }
}
