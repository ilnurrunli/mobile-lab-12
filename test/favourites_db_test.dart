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
}
