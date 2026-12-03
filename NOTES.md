# Lab 12 — Fetch, Remember, Store (People Book)

**Student:** Ilnur Fanisovich · **Partner:** TODO

## Status

| Item | Pts | State |
|---|---|---|
| Part 1 Setup (`p1-setup`) | 5 | Done: packages, INTERNET permission, `bin/peek.dart`, `test/fixtures/people.json`, questions below |
| Part 2 Models and API (`p2-api`) | 10 | Done: hand-written `Person`/`PeoplePage`, mixed postcode, string coordinates, null id; every failure → `ApiException` |
| Part 3 Cubit (`p3-cubit`) | 10 | Done: list as in the figure, Retry (same seed), pull to refresh (new seed), Load more, details without a second request |
| Part 4 shared_preferences (`p4-prefs`) | 15 | Done: four keys in `SettingsStore`, settings screen, theme/page size/nationalities/seed survive a restart, settings reload the list |
| Part 5 SQLite (`p5-sqlite`) | 20 | Done: add/remove/search/count, favourites screen with search + swipe to delete, note through `onUpgrade` (v1 → v2) |
| Tests | 10 | **25 tests**, none use the network or a phone (2 model, 3 API, 5 Cubit, 4 settings, 6 database, 2 DummyJSON, 3 whole-app widget tests) |
| NOTES.md | 5 | All five checkpoint questions + inline questions of Parts 1–5 |
| Stretch 1 Offline copy | 5 | Done (commit after `p5-sqlite`, DB **v3**: `cached_people`) |
| Stretch 2 Statistics | 5 | Done: `GROUP BY nat` and `AVG(age)` in SQL, card on the favourites screen |
| Stretch 3 Recent searches | 5 | Done: last five, newest first, no duplicates, tap to search again |
| Stretch 4 POST | 5 | Done: details → *Send to DummyJSON* shows the returned id |
| Screen recording | 5 | **TODO on a phone** (see the script at the end) |

`flutter analyze`: no issues. `flutter test`: 25 tests pass.

**Database versions:** `p5-sqlite` is at **version 2** (`note` added with `onUpgrade`) as Part 5 asks. Stretch goal 1 needed a second table. Changing version 2 after it was tagged would break every phone that already ran it (the lesson of T16/T19). So the cache came as **version 3** with its own `onUpgrade` step (`if (oldVersion < 3) CREATE TABLE cached_people`). A phone on v1 runs both steps, and a phone on v2 runs only the second. `test/favourites_db_test.dart` upgrades a real v1 file to the current version.

**Couldn't be done on this machine** (no Android SDK, Xcode or emulator installed): the Device Explorer / App Inspection questions (answered from the plugin source and marked), the "uninstall once" step of T16, the real-airplane-mode check and the screen recording. The same flows are covered by `test/app_test.dart`.

---

## Part 1 — questions

**Run `peek.dart` twice. Are the three people the same? Remove `seed` and run it twice more. What changed, and why does a seed matter for paging and for tests?**
With `seed=lab12` both runs printed the same three people: *Douglas*, *Ibralina*, *ایلیا*. `info` was the same too: `{seed: lab12, results: 3, page: 1, version: 1.4}`. Without `seed`, every run gave three different people (*Maja, حامد, Clyde*, then *Shivansh, آدرینا, Natalie*). The server also picked a new random seed each time (`e35a7bc40b5a5649`, `49f25fae7748991d`) and sent it back in `info.seed`. The seed fixes the random generator. Same seed + same page → same people. That is what makes paging work: page 2 of `lab12` is always the same "next part" of page 1 (I checked: `page=2` gave *Brice, Iida, Giulia* twice). Without a seed, "page 2" is just another random set that can repeat or skip people. For tests, a seed means a saved response (the fixture) still matches what the real API returns. Expected values such as names and uuids stay stable.

**In `people.json`, find an object nested two levels deep, a number that is sent as a string, and a value you could use as a unique id for a person.**
- Two levels deep: `results[i].location.street` (`{number, name}`), `location.coordinates` and `location.timezone`. Each one is an object inside `location`, which is inside the person.
- A number sent as a string: `location.coordinates.latitude` / `longitude`, e.g. `"87.3217"` and `"-113.9607"`. `timezone.offset` (`"+10:00"`) and `info.version` (`"1.4"`) are strings too.
- Unique id: `login.uuid`, e.g. `42f5dc11-3943-49d6-8f79-581949b5c22f`. `id.value` is not usable: it is a national ID, and for the third person (nat `IR`) it is `null` with an empty `id.name`.

**Request `results=20` with `nat=us,gb,nl` and print the `runtimeType` of every `postcode`. Which types do you see?**
Both `int` and `String`. With `seed=lab12`: US → `int` (5 people, e.g. `34228`), GB → `String` (11, e.g. `"FX0 8YS"`), NL → `String` (4, e.g. `"7265 FM"`, because Dutch postcodes contain letters). An unseeded run looked the same: US always `int`, GB and NL always `String`. So `postcode` has to be read with `.toString()`. Both `as int` and `as String` crash on one of the countries.

*Side finding:* `inc` takes part in the seeded generation too. `seed=lab12&inc=name,login` gave *Douglas, Antonino, Wilma* instead of *Douglas, Ibralina, ایلیا* (same uuids, different names). With the app's full `inc` list the people are the same as without `inc`. Still, the app must always send the same `inc`, or a saved seed would give different people.

**Add `gender=female` to the seeded request. Is the filter respected together with a seed? Record what you saw.**
No. `?results=3&seed=lab12&gender=female` returned exactly the same people as without the filter: *Douglas (male), Ibralina (female), ایلیا (male)*. With `results=10` I got 4 males and 6 females. Without a seed, `gender=female` returned 10 out of 10 females. The seed wins, and `gender` is ignored when a seed is present. (`nat` *is* respected together with a seed. The seeded `nat=us,gb,nl` request above only returned US/GB/NL.) That is why the app filters by nationality but has no gender setting.

**Look at `info`. There is no `total`. What does that mean for a Load more button?**
The API never says how many people exist or when the list ends. Random User can generate people for any seed and page, so there is no last page. A Load more button cannot be disabled by `page * results >= total`. It stays available and simply asks for `page + 1` with the same seed. The UI shows how many people are loaded ("Load more (40 shown)") instead of "40 of N". The state has to keep the seed and the page number itself, because the server does not keep any cursor for us.

## Part 2 — questions

**`coordinates.latitude` arrives as `"-69.8246"`. What happens with `as double`? What is the right call?**
`as double` is a cast, not a conversion. The value is a `String`, so it throws at runtime: `type 'String' is not a subtype of type 'double' in type cast`. Every person fails to parse. The right call is `double.parse(value)` (or `double.tryParse` when a fallback is wanted). `Person._toDouble` accepts both a `num` and a `String`, so the model also survives if the API ever sends a real number. A string that is not a number throws `FormatException`, and `PeopleApi` turns that into an `ApiException`.

**The response also contains `login.password` and its hashes. Your model ignores them. Why is ignoring every key you do not need the right default?**
- *Safety:* whatever the model holds can end up in the SQLite file, logs or crash reports. A password and its md5/sha hashes must never be stored on the phone, even fake ones.
- *Robustness:* every key you read is a key that can break you when it is renamed, becomes `null` or changes type (like `postcode`). Keys you never read cannot crash `fromJson`, and new keys the API adds later are ignored automatically.
- *Simplicity:* the flat `Person` maps 1:1 onto a table row. Unused fields would be extra columns, extra migrations and extra memory for nothing.

The same idea applies on the wire: `inc=name,location,email,login,dob,phone,id,picture,nat` asks the server not to send `registered`, `cell` and `gender` at all. `login` is included only because the uuid lives there.

**T6 — failures → `ApiException`** (`lib/data/people_api.dart`): timeout after 10 s → "The server took too long to answer…"; `http.ClientException` (no network, DNS failure) → "Could not reach the server…"; status ≠ 200 → "The server answered 503…"; `FormatException` from `jsonDecode` → "The server sent something that is not valid data."; an `error` key → "The service is having trouble: down"; a body that decodes but has the wrong shape (`TypeError`/`FormatException` inside `fromJson`) → "…a shape this app cannot read."

## Part 3 — questions

**Retry keeps the seed and pull to refresh changes it. Why is that the right behaviour for each?**
Retry answers "that request failed, please do it again". The user expects the list they were looking at (or about to see) to come back, so it must be the same seed. Otherwise a flaky connection would quietly replace people they had already scrolled past, and any page they had loaded would no longer match. `PeopleError` carries the seed that failed for exactly this reason. Pull to refresh answers "show me something new". Same seed + page 1 would return the same 20 people, so refresh would look broken. A new seed (`DateTime.now().millisecondsSinceEpoch`) gives a new random set and resets paging to page 1 of that seed.

**Lab 11 needed a second request for details and this lab does not. What in the two APIs explains the difference?**
DummyJSON (Lab 11) is a store of records with numeric ids and an endpoint per record (`/users/{id}`). The list could be trimmed to a few fields and the full record fetched on demand. randomuser.me stores nothing. People are generated from seed + page, there is no "get one person by id" endpoint, and every list item already is the complete person (name, location, coordinates, dob, picture, ...). So the details screen just receives the `Person` object from the list. A second request would not even be possible: asking again means regenerating the whole page.

## Part 4 — questions

**Sort these into belongs in shared_preferences or does not, with one reason each.**

| Value | shared_preferences? | Reason |
|---|---|---|
| The theme | **Belongs** | One `bool`, needed synchronously before the first frame (it is read in `main()` before `runApp`). |
| A login token | **Does not** | shared_preferences is a plain, unencrypted file (XML on Android, a plist on iOS). Anyone with a backup or a rooted phone can read it. Use the Keychain/Keystore, e.g. `flutter_secure_storage`. |
| 500 favourite people | **Does not** | Structured records that we sort, search and count. Preferences have no queries, the whole file is loaded into memory at start-up, and each change rewrites the whole file. That is a job for SQLite. |
| The last seed | **Belongs** | One short `String`, needed at start-up to show the same people again. |

**Misspell the key in one getter only. Does the compiler complain? What does the user see?**
No. A key is just a `String`, so `'page_sise'` compiles fine. The setter still writes `page_size`, but the getter reads a key nobody ever writes, gets `null` and falls back to the default. The user picks 50 people per page and the list reloads with 20 again. The chip jumps back, and after a restart the setting is "forgotten". There is no error anywhere. With `static const _kPageSize` used by both the getter and the setter, a typo would be in one place and still match on both sides.

**With Device Explorer in Android Studio, find the file where your values are stored. What format is it, and what do your keys look like inside?**
*(No Android device/emulator was available on this machine. Path and format below come from the `shared_preferences_android` 2.5.5 source this project uses. Confirm on the phone.)*
`/data/data/com.lab12.people_book/shared_prefs/FlutterSharedPreferences.xml`. It is a plain XML file. The classic `SharedPreferences` class prefixes every key with `flutter.`, a Dart `int` is stored as a `long`, and a `List<String>` becomes a string with a fixed marker followed by JSON:
```xml
<map>
    <boolean name="flutter.dark_mode" value="true" />
    <long name="flutter.page_size" value="50" />
    <string name="flutter.seed">1764745123456</string>
    <string name="flutter.nationalities">VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu![&quot;gb&quot;,&quot;nl&quot;]</string>
</map>
```
(The marker is base64 for "This is the prefix for a list.") On iOS the same keys go to `Library/Preferences/com.lab12.peopleBook.plist` (NSUserDefaults).

**Uninstall the app and install it again. What happened to the settings?**
They are gone. Uninstalling deletes the app's data directory, including `shared_prefs/`. The app starts in light mode with 20 per page and all nationalities. A new seed is created, so the list shows different people. (Exception: Android Auto Backup is on by default, `allowBackup`. If a cloud backup already ran, Android can restore the file on reinstall.)

## Part 5

**T16 — column types** (`lib/data/favourites_db.dart`): `birthday TEXT` (ISO-8601 in UTC, e.g. `1974-12-25T11:12:23.781Z`), `latitude REAL`, `longitude REAL`, `id_value TEXT` (nullable, no `NOT NULL`).
*Why TEXT for the birthday:* SQLite has no date type. ISO-8601 text is readable in App Inspection, sorts chronologically as plain text, works with SQLite's `date()`/`strftime()`, and `DateTime.parse` reads it back exactly. `INTEGER` milliseconds would also work (smaller, fast to compare), but it is unreadable when you inspect the table. `saved_at` stays `INTEGER` milliseconds because it is only used for `ORDER BY`.

**T19 — migration:** `FavouritesDb.version = 2`. `onCreate` has the `note` column for new installs. `onUpgrade` runs `ALTER TABLE favourites ADD COLUMN note TEXT` when `oldVersion < 2`. `test/favourites_db_test.dart` → *"a version 1 file is upgraded to version 2 without losing rows"* builds a real version-1 file, opens it with the app code, and checks that the old row is still there and can take a note.

### Questions

**Write `search` once with the text interpolated into the SQL string and search for `O'Brien`. What happens, and what does `whereArgs` do differently?**
`where: "first_name LIKE '%$text%'"` turns into `LIKE '%O'Brien%'`. The apostrophe closes the string literal early, SQLite cannot parse the rest, and the query throws (sqlite3 shell, same statement: `Error: in prepare, near "Brien": syntax error`). In sqflite that is a `DatabaseException`, and the search screen breaks for anyone with an apostrophe in their name. Worse, the user's text is now *code*. Typing `x' OR 1=1 OR '` gives `LIKE '%x' OR 1=1 OR '%'`, and that returned every row when I tried it. This is SQL injection. With `where: 'first_name LIKE ?'` + `whereArgs: ['%$text%']` the statement is compiled first and the value is bound separately as data. A quote is then just a character: `search("O'Brien")` returns no rows instead of crashing (tested). Our version also escapes `%` and `_`, so they match themselves.

**After T16, the app on a phone that already had the database fails with `no such column`. Why? Name two ways to fix it and say which one is acceptable for an app that real users have installed.**
`onCreate` only runs when the database file does not exist yet. On a phone that already had `people_book.db` at version 1, the file and its old table stay as they were. Editing the `CREATE TABLE` text changes nothing there, so `INSERT`/`SELECT` with `birthday`, `latitude`, … fails (`table favourites has no column named birthday` / `no such column: birthday`).
1. Uninstall the app, or clear its data, so the file is recreated by `onCreate`. That deletes every favourite. It is fine on a developer's phone, never for users.
2. Raise `version` and write `onUpgrade` with `ALTER TABLE … ADD COLUMN …` for each new column (a `NOT NULL` column needs a `DEFAULT`). Existing rows are kept. **This is the only acceptable fix for real users**, and it is what T19 does for `note`.

**Why does the table store the whole person and not only the uuid?**
A uuid alone cannot be turned back into a person. randomuser.me stores nothing and has no "get by uuid" endpoint. People only exist as the output of seed + page + `inc`, and the seed changes on every pull to refresh. The favourites screen must also work in airplane mode. So the name, picture URLs, address, birthday, coordinates and so on must all be in the row. (The pictures themselves are not stored, only their URLs. Offline, the avatar falls back to the icon through `errorBuilder`.)

**Open the database with App Inspection in Android Studio and run `SELECT nat, COUNT(*) FROM favourites GROUP BY nat`. Paste the result.**
*TODO on the phone: no Android device/emulator was available on this machine.* The same SQL runs inside the app (stretch goal 2 shows it on the favourites screen). Paste the App Inspection output here, e.g.:
```
nat | COUNT(*)
----+---------
GB  | 2
US  | 1
```

**Airplane mode / restart:** checked in `test/app_test.dart` (*"list → star → favourites with a note, then a full restart offline"*). The test rebuilds the app with a closed and reopened database file and a network that throws. Favourites, count, note, search and swipe to delete still work. **TODO:** repeat it on a real phone for the recording.

---

## Stretch goals

1. **Offline copy of the list** (`FavouritesDb.saveCachedPeople` / `cachedPeople`, `PeopleCubit._saveOfflineCopy`). After every successful load or Load more, the list on screen is written to `cached_people`. That is one `batch` (a `DELETE` plus one `INSERT` per person with its `position`) inside one `transaction`, so the copy is never half old and half new. I store the whole visible list, not only the last page, because that is what the user was looking at. When `load()` fails and the copy is not empty, the Cubit emits `PeopleLoaded(offline: true)`. The screen shows a banner *"Offline: showing N saved people"* with Retry, and there is no Load more (no next page can be fetched). With no copy, the old error + Retry screen is shown. Tests: `people_cubit_test.dart` (offline group), `favourites_db_test.dart`, `app_test.dart`.
2. **Statistics** (`FavouritesDb.stats`): `SELECT nat, COUNT(*) AS count FROM favourites GROUP BY nat ORDER BY count DESC, nat` and `SELECT AVG(age) AS average_age FROM favourites`. Both are computed by SQLite, Dart only displays them (card at the top of the favourites screen). No user input goes into these queries.
3. **Recent searches** (`SettingsStore.recentSearches` / `addRecentSearch`, key `recent_searches`): saved when the user submits a search (keyboard search button) or taps a chip. Newest first, an older copy with the same text (any case) is removed, at most five, empty text ignored. `reset()` leaves them alone because they are not a setting.
4. **POST request** (`DummyJsonApi.addUser`, `UploadCubit`): on the details screen of a favourite, *Send to DummyJSON* POSTs the person as JSON to `https://dummyjson.com/users/add` and shows the id. When I tried it, DummyJSON answered `201` with `"id": 209` (it has 208 users). **Why that person cannot be fetched afterwards:** DummyJSON only *simulates* writes. It validates the body, adds `id = total + 1` and echoes it back, but never saves anything. `GET https://dummyjson.com/users/209` right after the POST answered `404 {"message":"User with id '209' not found"}`. Every client that POSTs gets the same "next" id. A fake API is fine for testing a request, but the saving still has to happen on the phone (Part 5).

---

## Checkpoint questions

**1. Trace one person from the HTTP response to a favourites row, and back onto the screen after a restart with no network.**

| Step | Type | File |
|---|---|---|
| `http.Client.get(uri)` returns the body | `String` (JSON text) | `lib/data/people_api.dart` → `_get` |
| `jsonDecode` | `Map<String, dynamic>` with `results` + `info` | `people_api.dart` → `_get` |
| `PeoplePage.fromJson` → `Person.fromJson` for each item (nested `name`/`location`/`picture`/`dob` flattened, postcode `toString()`, coordinates `double.parse`) | `PeoplePage` → `List<Person>` | `lib/models/people_page.dart`, `lib/models/person.dart` |
| `emit(PeopleLoaded(people, seed, page))` | state | `lib/cubit/people_cubit.dart` |
| `BlocBuilder` draws a `PersonTile`, the user taps the star → `FavouritesCubit.toggle(person)` | widget → Cubit | `lib/screens/people_screen.dart`, `lib/widgets/favourite_star.dart`, `lib/cubit/favourites_cubit.dart` |
| `person.toMap()` + `saved_at` → `db.insert('favourites', …, replace)` | `Map<String, Object?>` → SQLite row (TEXT/INTEGER/REAL columns; birthday as ISO TEXT) | `person.dart`, `lib/data/favourites_db.dart` |
| *App closed. Restart in airplane mode.* `main()` awaits `FavouritesDb.open()` (file exists, version matches, so neither `onCreate` nor `onUpgrade` runs) | `Database` | `lib/main.dart`, `favourites_db.dart` |
| `FavouritesCubit.load()` → `db.query('favourites', orderBy: 'saved_at DESC')` | `List<Map<String, Object?>>` rows | `favourites_db.dart` → `all()` |
| `Person.fromMap(row)` | `Person` (with `note`) | `person.dart` |
| `emit(FavouritesLoaded(people, all, count, stats, …))` → `BlocBuilder` → `PersonTile` | state → widget | `favourites_cubit.dart`, `lib/screens/favourites_screen.dart` |

The network is not touched on the way back. Only the picture URL fails offline, and `errorBuilder` draws an icon instead.

**2. Three places for data: one thing each keeps, and why it does not belong in the other two.**
- **Network (randomuser.me):** fresh people, any number, for any seed and page. They cannot live in preferences or SQLite *ahead of time* because there are endless pages, and generating them is the server's job. The API cannot store anything back.
- **shared_preferences:** the settings (dark mode, page size, nationalities, seed). They are a handful of small key/values needed synchronously at start-up (the first frame already has the right theme). The network cannot keep them because it is read-only and stateless. SQLite would be a whole table, a schema and an async query for four values.
- **SQLite:** the favourites (and the offline copy of the list). They are structured records that we sort (`ORDER BY saved_at`), search (`LIKE ?`), count (`COUNT(*)`), group (`GROUP BY nat`) and change (`UPDATE … note`). Preferences have no queries and rewrite the whole file on each change. The network cannot store them and cannot return a person by uuid, and favourites must work offline.

**3. What do `seed` and `page` do together, and why does the app save the seed?**
The seed picks one endless, repeatable list of generated people, and `page` (with a fixed `results` and `inc`) picks a slice of it. Same seed + page → same people, so page 2 is really the continuation of page 1 and Load more never repeats or skips anyone. Without a seed every request is a new random set and "page 2" means nothing. The app saves the seed in shared_preferences so the list looks the same after a restart: same people, same order, and a favourite you just starred is still in the list. Pull to refresh writes a new seed, and that new list is also what comes back next time.

**4. When does `onCreate` run and when does `onUpgrade` run? What does a user lose if your fix for a schema change is to reinstall the app?**
`onCreate` runs only when the database file does not exist yet (first launch after install, or after the data was cleared). It builds the newest schema directly. `onUpgrade(db, oldVersion, newVersion)` runs when the file exists but its stored `user_version` is lower than the `version` passed to `openDatabase` (an app update). It must change the old tables step by step (`if (oldVersion < 2) …`, `if (oldVersion < 3) …`) without dropping data. If the "fix" is to reinstall, the user loses everything in the app's data directory: every favourite and its note, the offline copy, and all shared_preferences settings including the seed. Real users will not reinstall; they get the crash (`no such column`) instead.

**5. Why must every value in a query go through `?`, and why are preference keys constants? Give the bug each rule prevents.**
- **`?` with `whereArgs`:** the SQL text is compiled on its own and values are bound as data, so no character in a value can change the statement. *Bug prevented:* SQL injection and broken queries. Searching for `O'Brien` with an interpolated string fails with `near "Brien": syntax error`, and `x' OR 1=1 OR '` returns every row. (Lab rule 6: an interpolated query scores zero.)
- **Constant keys:** a key is just a string, and the compiler cannot see a typo in it. *Bug prevented:* the silent lost setting. The setter writes `page_size`, a getter reads `page_sise`, gets `null` and returns the default, so the user's choice "does not save" and no error is ever shown. With one `static const _kPageSize` used by both getter and setter, a typo is impossible to make on only one side.

---

## Screen recording (TODO on a phone, under 60 s)

Script that matches the checklist:
1. List loads → scroll → **Load more**.
2. **Settings** → toggle dark mode, pick 50 per page or a nationality → back, the list reloads.
3. Star two people (list and details).
4. On one favourite: **Add a note** → Save.
5. Swipe the app away (full restart) → same theme, same people.
6. Turn on **airplane mode**, restart → People shows the *Offline* banner. **Favourites** shows both people, the note, the statistics and search.

Run it with `flutter run --release` on an Android phone or emulator and record with the emulator's screen recorder or `adb shell screenrecord /sdcard/people_book.mp4`.
