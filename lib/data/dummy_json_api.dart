import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/person.dart';
import 'people_api.dart' show ApiException;

/// Stretch goal 4: randomuser.me only answers GET, so a POST goes to the
/// DummyJSON API from Lab 11. It simulates the insert and stores nothing.
class DummyJsonApi {
  DummyJsonApi({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  static final _addUser = Uri.https('dummyjson.com', '/users/add');

  /// Sends [person] as a JSON body and returns the id DummyJSON gives back.
  Future<int> addUser(Person person) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            _addUser,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(toDummyJson(person)),
          )
          .timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const ApiException('DummyJSON took too long to answer. Try again.');
    } on http.ClientException {
      throw const ApiException('Could not reach DummyJSON. Check your internet connection.');
    }
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw ApiException('DummyJSON answered ${response.statusCode}.');
    }
    try {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return json['id'] as int;
    } on FormatException {
      throw const ApiException('DummyJSON sent something that is not valid data.');
    } on TypeError {
      throw const ApiException('DummyJSON did not send back an id.');
    }
  }

  /// The person in DummyJSON's user shape (camelCase, nested address).
  static Map<String, Object?> toDummyJson(Person p) => {
        'firstName': p.firstName,
        'lastName': p.lastName,
        'age': p.age,
        'email': p.email,
        'phone': p.phone,
        'birthDate': '${p.birthday.year}-${p.birthday.month}-${p.birthday.day}',
        'address': {
          'city': p.city,
          'country': p.country,
          'postalCode': p.postcode,
          'coordinates': {'lat': p.latitude, 'lng': p.longitude},
        },
      };
}
