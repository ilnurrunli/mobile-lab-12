import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:people_book/models/people_page.dart';
import 'package:people_book/models/person.dart';

Map<String, dynamic> loadFixture() =>
    jsonDecode(File('test/fixtures/people.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  test('fixture gives three people with a String postcode and double coordinates', () {
    final page = PeoplePage.fromJson(loadFixture());

    expect(page.people, hasLength(3));
    expect(page.seed, 'lab12');
    expect(page.page, 1);

    final first = page.people.first;
    expect(first.uuid, '42f5dc11-3943-49d6-8f79-581949b5c22f');
    expect(first.fullName, 'Douglas Cruz');
    expect(first.postcode, isA<String>());
    expect(first.postcode, '20672'); // sent as a number in the JSON
    expect(first.latitude, isA<double>());
    expect(first.latitude, 87.3217); // sent as "87.3217"
    expect(first.longitude, -113.9607);
    expect(first.birthday, DateTime.utc(1974, 12, 25, 11, 12, 23, 781));
    expect(first.idValue, '240-62-2170');
    for (final p in page.people) {
      expect(p.postcode, isA<String>());
      expect(p.latitude, isA<double>());
      expect(p.longitude, isA<double>());
    }
    expect(page.people.last.idValue, isNull); // IR sends id.value: null
  });

  test('a hand-written map with postcode 12345 and id.value null does not crash', () {
    final person = Person.fromJson({
      'name': {'title': 'Ms', 'first': 'Ada', 'last': 'Lovelace'},
      'location': {
        'city': 'London',
        'country': 'United Kingdom',
        'postcode': 12345,
        'coordinates': {'latitude': '-69.8246', 'longitude': '12.5'},
      },
      'email': 'ada@example.com',
      'login': {'uuid': 'abc-123'},
      'dob': {'date': '1990-05-01T10:00:00.000Z', 'age': 36},
      'phone': '0123',
      'id': {'name': '', 'value': null},
      'picture': {'large': 'l.jpg', 'medium': 'm.jpg', 'thumbnail': 't.jpg'},
      'nat': 'GB',
    });

    expect(person.postcode, '12345');
    expect(person.idValue, isNull);
    expect(person.latitude, -69.8246);
    expect(person.birthday.year, 1990);
  });
}
