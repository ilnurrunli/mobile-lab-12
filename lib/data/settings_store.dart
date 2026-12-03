import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

/// The only class that touches shared_preferences: a few small settings,
/// each behind a typed getter and setter.
class SettingsStore {
  SettingsStore(this._prefs);
  final SharedPreferences _prefs;

  static const _kDarkMode = 'dark_mode';
  static const _kPageSize = 'page_size';
  static const _kNationalities = 'nationalities';
  static const _kSeed = 'seed';

  static const defaultPageSize = 20;

  bool get darkMode => _prefs.getBool(_kDarkMode) ?? false;
  Future<void> setDarkMode(bool value) => _prefs.setBool(_kDarkMode, value);

  int get pageSize => _prefs.getInt(_kPageSize) ?? defaultPageSize;
  Future<void> setPageSize(int value) => _prefs.setInt(_kPageSize, value);

  /// Empty means "all nationalities".
  List<String> get nationalities => _prefs.getStringList(_kNationalities) ?? const [];
  Future<void> setNationalities(List<String> value) => _prefs.setStringList(_kNationalities, value);

  /// The seed of the list the user is looking at. Created and saved the first
  /// time it is read, so the same people come back after a restart.
  String get seed {
    final saved = _prefs.getString(_kSeed);
    if (saved != null) return saved;
    final created = newSeed();
    // The value in memory changes at once; the disk write can finish later.
    unawaited(_prefs.setString(_kSeed, created));
    return created;
  }

  Future<void> setSeed(String value) => _prefs.setString(_kSeed, value);

  Future<void> reset() async {
    await _prefs.remove(_kDarkMode);
    await _prefs.remove(_kPageSize);
    await _prefs.remove(_kNationalities);
    await _prefs.remove(_kSeed);
  }

  static String newSeed() => DateTime.now().millisecondsSinceEpoch.toString();
}
