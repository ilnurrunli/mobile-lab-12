import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:people_book/data/favourites_db.dart';
import 'package:people_book/models/people_page.dart';
import 'package:people_book/models/person.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

List<Person> fixturePeople() => PeoplePage.fromJson(
      jsonDecode(File('test/fixtures/people.json').readAsStringSync()) as Map<String, dynamic>,
    ).people;

void main() {
  sqfliteFfiInit();

  late FavouritesDb db;
  late List<Person> people;

  setUp(() async {
    db = await FavouritesDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    people = fixturePeople();
  });

  tearDown(() => db.close());

  test('all() returns the newest first and adding the same person again keeps count at 2', () async {
    final [douglas, ibralina, _] = people;
    await db.add(douglas, savedAt: DateTime(2026, 12, 1));
    await db.add(ibralina, savedAt: DateTime(2026, 12, 2));

    final all = await db.all();
    expect(all.map((p) => p.uuid), [ibralina.uuid, douglas.uuid]);
    expect(await db.count(), 2);

    await db.add(douglas, savedAt: DateTime(2026, 12, 3));
    expect(await db.count(), 2);
    expect((await db.all()).first.uuid, douglas.uuid);

    // The row reads back into the same Person, nullable id and all.
    final row = all.last;
    expect(row.fullName, douglas.fullName);
    expect(row.postcode, douglas.postcode);
    expect(row.birthday, douglas.birthday);
    expect(row.latitude, douglas.latitude);
    expect(row.idValue, douglas.idValue);
  });

  test('after remove, isFavourite is false', () async {
    final person = people.first;
    await db.add(person);
    expect(await db.isFavourite(person.uuid), isTrue);

    await db.remove(person.uuid);

    expect(await db.isFavourite(person.uuid), isFalse);
    expect(await db.count(), 0);
  });

  test('search matches first or last name and treats quotes and % as text', () async {
    for (final p in people) {
      await db.add(p);
    }
    expect((await db.search('doug')).single.firstName, 'Douglas');
    expect((await db.search('MATA')).single.lastName, 'da Mata');
    expect(await db.search("O'Brien"), isEmpty);
    expect(await db.search('%'), isEmpty);
  });

  test('a version 1 file is upgraded to the current version without losing rows', () async {
    final dir = await Directory.systemTemp.createTemp('people_book_test');
    final path = '${dir.path}/people_book.db';
    addTearDown(() => dir.delete(recursive: true));

    // The table exactly as Part 5 shipped it at version 1 (no note column).
    final v1 = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => db.execute('''
          CREATE TABLE favourites (
            uuid TEXT PRIMARY KEY, first_name TEXT NOT NULL, last_name TEXT NOT NULL,
            email TEXT NOT NULL, phone TEXT NOT NULL, city TEXT NOT NULL,
            country TEXT NOT NULL, postcode TEXT NOT NULL, nat TEXT NOT NULL,
            age INTEGER NOT NULL, thumbnail TEXT NOT NULL, picture TEXT NOT NULL,
            birthday TEXT NOT NULL, latitude REAL NOT NULL, longitude REAL NOT NULL,
            id_value TEXT, saved_at INTEGER NOT NULL
          )'''),
      ),
    );
    final person = people.first;
    await v1.insert('favourites', {...person.toMap(), 'saved_at': 1});
    await v1.close();

    final upgraded = await FavouritesDb.open(factory: databaseFactoryFfi, path: path);
    addTearDown(upgraded.close);

    expect(await upgraded.count(), 1);
    await upgraded.updateNote(person.uuid, 'Met at the lab');
    final saved = (await upgraded.all()).single;
    expect(saved.uuid, person.uuid);
    expect(saved.note, 'Met at the lab');
    expect(await upgraded.cachedPeople(), isEmpty); // version 3 table exists too
  });

  test('the offline copy is replaced as a whole and keeps the order', () async {
    await db.saveCachedPeople(people);
    expect((await db.cachedPeople()).map((p) => p.uuid), people.map((p) => p.uuid));

    await db.saveCachedPeople(people.reversed.take(2).toList());
    final cached = await db.cachedPeople();
    expect(cached.map((p) => p.uuid), [people[2].uuid, people[1].uuid]);
    expect(await db.count(), 0, reason: 'the cache is not the favourites table');
  });

  test('statistics come from SQL: favourites per nationality and the average age', () async {
    expect((await db.stats()).averageAge, isNull);

    for (final p in people) {
      await db.add(p);
    }
    final ages = people.map((p) => p.age);
    final stats = await db.stats();

    expect(stats.averageAge, closeTo(ages.reduce((a, b) => a + b) / ages.length, 1e-9));
    expect(stats.perNationality.map((g) => g.count).reduce((a, b) => a + b), 3);
    expect(stats.perNationality.map((g) => g.nat), containsAll(['US', 'BR', 'IR']));
  });
}
