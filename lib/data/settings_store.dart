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
  static const _kRecentSearches = 'recent_searches';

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

  /// The last five favourites searches, newest first (stretch goal 3).
  /// Not a setting, so [reset] leaves it alone.
  List<String> get recentSearches => _prefs.getStringList(_kRecentSearches) ?? const [];

  /// Puts [text] first, drops an older copy of it (ignoring case), keeps five.
  Future<List<String>> addRecentSearch(String text) async {
    final query = text.trim();
    if (query.isEmpty) return recentSearches;
    final next = [
      query,
      ...recentSearches.where((s) => s.toLowerCase() != query.toLowerCase()),
    ].take(maxRecentSearches).toList();
    await _prefs.setStringList(_kRecentSearches, next);
    return next;
  }

  static const maxRecentSearches = 5;

  Future<void> reset() async {
    await _prefs.remove(_kDarkMode);
    await _prefs.remove(_kPageSize);
    await _prefs.remove(_kNationalities);
    await _prefs.remove(_kSeed);
  }

  static String newSeed() => DateTime.now().millisecondsSinceEpoch.toString();
}
