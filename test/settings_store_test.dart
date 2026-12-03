import 'package:flutter_test/flutter_test.dart';
import 'package:people_book/data/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('an empty store gives the defaults', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SettingsStore(await SharedPreferences.getInstance());

    expect(store.darkMode, isFalse);
    expect(store.pageSize, 20);
    expect(store.nationalities, isEmpty);
  });

  test('values written by one store are read back by a second store', () async {
    SharedPreferences.setMockInitialValues({});
    final first = SettingsStore(await SharedPreferences.getInstance());
    await first.setPageSize(50);
    await first.setNationalities(['gb', 'nl', 'us']);
    await first.setDarkMode(true);

    final second = SettingsStore(await SharedPreferences.getInstance());

    expect(second.pageSize, 50);
    expect(second.nationalities, ['gb', 'nl', 'us']);
    expect(second.darkMode, isTrue);
  });

  test('seed is created once, then kept; reset removes all four keys', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = SettingsStore(prefs);

    final seed = store.seed;
    expect(seed, isNotEmpty);
    expect(store.seed, seed);
    expect(prefs.getString('seed'), seed);

    await store.setPageSize(10);
    await store.reset();
    expect(prefs.getKeys(), isEmpty);
    expect(store.pageSize, 20);
  });

  test('recent searches: newest first, no duplicates, at most five', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SettingsStore(await SharedPreferences.getInstance());

    for (final text in ['ann', 'bob', 'cy', 'dee', 'eve', 'Bob', 'fay', '  ']) {
      await store.addRecentSearch(text);
    }

    expect(store.recentSearches, ['fay', 'Bob', 'eve', 'dee', 'cy']);
    await store.reset();
    expect(store.recentSearches, hasLength(5), reason: 'not a setting');
  });
}
