import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/person.dart';

/// The only class that touches SQLite. Every value goes through `?`.
class FavouritesDb {
  FavouritesDb(this._db);
  final Database _db;

  static const _table = 'favourites';

  /// 1: first release. 2: `note` column (T19).
  static const version = 2;

  static Future<FavouritesDb> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final db = await f.openDatabase(
      path ?? join(await f.getDatabasesPath(), 'people_book.db'),
      options: OpenDatabaseOptions(
        version: version,
        // A new install gets the newest table in one go...
        onCreate: (db, version) => db.execute('''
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
          )'''),
        // ...a phone that already has an older file is changed step by step,
        // keeping every row it already holds.
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute('ALTER TABLE $_table ADD COLUMN note TEXT');
          }
        },
      ),
    );
    return FavouritesDb(db);
  }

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

  /// An empty note is stored as NULL.
  Future<void> updateNote(String uuid, String? note) => _db.update(
        _table,
        {'note': (note == null || note.trim().isEmpty) ? null : note.trim()},
        where: 'uuid = ?',
        whereArgs: [uuid],
      );

  Future<void> close() => _db.close();
}
