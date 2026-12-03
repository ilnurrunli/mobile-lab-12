import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/favourite_stats.dart';
import '../models/person.dart';

/// The only class that touches SQLite. Every value goes through `?`.
class FavouritesDb {
  FavouritesDb(this._db);
  final Database _db;

  static const _table = 'favourites';
  static const _cache = 'cached_people';

  /// 1: first release. 2: `note` column (T19). 3: `cached_people` table
  /// (stretch goal 1: offline copy of the list).
  static const version = 3;

  static Future<FavouritesDb> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final db = await f.openDatabase(
      path ?? join(await f.getDatabasesPath(), 'people_book.db'),
      options: OpenDatabaseOptions(
        version: version,
        // A new install gets the newest table in one go...
        onCreate: (db, version) async {
          await db.execute('''
          CREATE TABLE $_table (
            uuid       TEXT PRIMARY KEY,
            first_name TEXT NOT NULL,
            last_name  TEXT NOT NULL,
            email      TEXT NOT NULL,
            phone      TEXT NOT NULL,
            city       TEXT NOT NULL,
            country    TEXT NOT NULL,
            postcode   TEXT NOT NULL,
            nat        TEXT NOT NULL,
            age        INTEGER NOT NULL,
            thumbnail  TEXT NOT NULL,
            picture    TEXT NOT NULL,
            birthday   TEXT NOT NULL,
            latitude   REAL NOT NULL,
            longitude  REAL NOT NULL,
            id_value   TEXT,
            saved_at   INTEGER NOT NULL,
            note       TEXT
          )''');
          await _createCache(db);
        },
        // ...a phone that already has an older file is changed step by step,
        // keeping every row it already holds.
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute('ALTER TABLE $_table ADD COLUMN note TEXT');
          }
          if (oldVersion < 3) {
            await _createCache(db);
          }
        },
      ),
    );
    return FavouritesDb(db);
  }

  /// The last list the network gave, in the order it was shown.
  static Future<void> _createCache(DatabaseExecutor db) => db.execute('''
        CREATE TABLE $_cache (
          position   INTEGER PRIMARY KEY,
          uuid       TEXT NOT NULL,
          first_name TEXT NOT NULL,
          last_name  TEXT NOT NULL,
          email      TEXT NOT NULL,
          phone      TEXT NOT NULL,
          city       TEXT NOT NULL,
          country    TEXT NOT NULL,
          postcode   TEXT NOT NULL,
          nat        TEXT NOT NULL,
          age        INTEGER NOT NULL,
          thumbnail  TEXT NOT NULL,
          picture    TEXT NOT NULL,
          birthday   TEXT NOT NULL,
          latitude   REAL NOT NULL,
          longitude  REAL NOT NULL,
          id_value   TEXT
        )''');

  /// [savedAt] lets a test control the order; the app uses "now".
  Future<void> add(Person person, {DateTime? savedAt}) => _db.insert(
        _table,
        {...person.toMap(), 'saved_at': (savedAt ?? DateTime.now()).millisecondsSinceEpoch},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<List<Person>> all() async {
    final rows = await _db.query(_table, orderBy: 'saved_at DESC');
    return rows.map(Person.fromMap).toList();
  }

  Future<void> remove(String uuid) =>
      _db.delete(_table, where: 'uuid = ?', whereArgs: [uuid]);

  Future<bool> isFavourite(String uuid) async {
    final rows = await _db.query(
      _table,
      columns: ['uuid'],
      where: 'uuid = ?',
      whereArgs: [uuid],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<int> count() async =>
      Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) FROM $_table')) ?? 0;

  /// First or last name contains [text]. `%` and `_` typed by the user are
  /// escaped, so they match themselves instead of acting as wildcards.
  Future<List<Person>> search(String text) async {
    final escaped = text.trim().replaceAllMapped(RegExp(r'[\\%_]'), (m) => '\\${m[0]}');
    final pattern = '%$escaped%';
    final rows = await _db.query(
      _table,
      where: r"first_name LIKE ? ESCAPE '\' OR last_name LIKE ? ESCAPE '\'",
      whereArgs: [pattern, pattern],
      orderBy: 'saved_at DESC',
    );
    return rows.map(Person.fromMap).toList();
  }

  /// Favourites per nationality and the average age, both done by SQL.
  Future<FavouriteStats> stats() async {
    final groups = await _db.rawQuery(
      'SELECT nat, COUNT(*) AS count FROM $_table GROUP BY nat ORDER BY count DESC, nat',
    );
    final average = await _db.rawQuery('SELECT AVG(age) AS average_age FROM $_table');
    return FavouriteStats(
      perNationality: [
        for (final row in groups) (nat: row['nat'] as String, count: row['count'] as int),
      ],
      averageAge: (average.first['average_age'] as num?)?.toDouble(),
    );
  }

  /// An empty note is stored as NULL.
  Future<void> updateNote(String uuid, String? note) => _db.update(
        _table,
        {'note': (note == null || note.trim().isEmpty) ? null : note.trim()},
        where: 'uuid = ?',
        whereArgs: [uuid],
      );

  /// Replaces the offline copy with [people]: one batch inside one
  /// transaction, so the copy is either the old list or the new one, never
  /// half of each.
  Future<void> saveCachedPeople(List<Person> people) => _db.transaction((txn) async {
        final batch = txn.batch();
        batch.delete(_cache);
        for (final (i, person) in people.indexed) {
          batch.insert(_cache, {...person.toMap(), 'position': i});
        }
        await batch.commit(noResult: true);
      });

  Future<List<Person>> cachedPeople() async {
    final rows = await _db.query(_cache, orderBy: 'position');
    return rows.map(Person.fromMap).toList();
  }

  Future<void> close() => _db.close();
}
