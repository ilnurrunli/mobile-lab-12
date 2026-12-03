import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:people_book/data/people_api.dart';

void main() {
  test('status 200 with {"error": "down"} makes getPeople throw an ApiException', () {
    final api = PeopleApi(
      client: MockClient((_) async => http.Response(jsonEncode({'error': 'down'}), 200)),
    );

    expect(api.getPeople(seed: 'lab12'), throwsA(isA<ApiException>()));
  });

  test('sends seed, page, results, inc and nat, and parses the fixture', () async {
    late Uri seen;
    final api = PeopleApi(
      client: MockClient((request) async {
        seen = request.url;
        return http.Response.bytes(File('test/fixtures/people.json').readAsBytesSync(), 200);
      }),
    );

    final page = await api.getPeople(seed: 'abc', page: 2, results: 10, nats: ['us', 'gb']);

    expect(seen.host, 'randomuser.me');
    expect(seen.path, '/api/1.4/');
    expect(seen.queryParameters, containsPair('seed', 'abc'));
    expect(seen.queryParameters, containsPair('page', '2'));
    expect(seen.queryParameters, containsPair('results', '10'));
    expect(seen.queryParameters, containsPair('nat', 'us,gb'));
    expect(seen.queryParameters['inc'], contains('login'));
    expect(page.people, hasLength(3));
  });

  test('bad status, broken JSON and a lost connection all end as ApiException', () async {
    Future<void> expectApiException(MockClientHandler handler) => expectLater(
          PeopleApi(client: MockClient(handler)).getPeople(seed: 'x'),
          throwsA(isA<ApiException>()),
        );

    await expectApiException((_) async => http.Response('oops', 503));
    await expectApiException((_) async => http.Response('<html>not json</html>', 200));
    await expectApiException((_) async => http.Response('{"results": "nope"}', 200));
    await expectApiException((_) async => throw http.ClientException('no network'));
  });
}
