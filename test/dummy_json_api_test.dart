import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:people_book/data/dummy_json_api.dart';
import 'package:people_book/data/people_api.dart';
import 'package:people_book/models/person.dart';

final person = Person(
  uuid: 'abc',
  firstName: 'Ada',
  lastName: 'Lovelace',
  email: 'ada@example.com',
  phone: '0123',
  city: 'London',
  country: 'United Kingdom',
  postcode: 'N1 9GU',
  nat: 'GB',
  age: 36,
  thumbnail: 't.jpg',
  picture: 'l.jpg',
  birthday: DateTime.utc(1990, 5, 1),
  latitude: 51.5,
  longitude: -0.1,
);

void main() {
  test('POSTs the person as JSON to /users/add and returns the new id', () async {
    late http.Request sent;
    final api = DummyJsonApi(
      client: MockClient((request) async {
        sent = request;
        return http.Response('{"id": 209, "firstName": "Ada"}', 201);
      }),
    );

    expect(await api.addUser(person), 209);
    expect(sent.method, 'POST');
    expect(sent.url.toString(), 'https://dummyjson.com/users/add');
    expect(sent.headers['Content-Type'], startsWith('application/json'));
    final body = jsonDecode(sent.body) as Map<String, dynamic>;
    expect(body['firstName'], 'Ada');
    expect(body['birthDate'], '1990-5-1');
    expect(body['address']['coordinates'], {'lat': 51.5, 'lng': -0.1});
  });

  test('a failed POST ends as an ApiException', () async {
    final api = DummyJsonApi(client: MockClient((_) async => http.Response('nope', 500)));
    expect(api.addUser(person), throwsA(isA<ApiException>()));
  });
}
