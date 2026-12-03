import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:people_book/cubit/people_cubit.dart';
import 'package:people_book/data/people_api.dart';

PeopleApi fixtureApi() => PeopleApi(
      client: MockClient(
        (_) async => http.Response.bytes(File('test/fixtures/people.json').readAsBytesSync(), 200),
      ),
    );

void main() {
  blocTest<PeopleCubit, PeopleState>(
    'load() gives PeopleLoading then PeopleLoaded',
    build: () => PeopleCubit(fixtureApi()),
    act: (cubit) => cubit.load(),
    expect: () => [isA<PeopleLoading>(), isA<PeopleLoaded>()],
  );

  final requested = <Uri>[];
  blocTest<PeopleCubit, PeopleState>(
    'loadMore() asks for the next page with the same seed and appends it',
    build: () => PeopleCubit(PeopleApi(
      client: MockClient((request) async {
        requested.add(request.url);
        return http.Response.bytes(File('test/fixtures/people.json').readAsBytesSync(), 200);
      }),
    )),
    act: (cubit) async {
      await cubit.load(seed: 'lab12');
      await cubit.loadMore();
    },
    expect: () => [
      isA<PeopleLoading>(),
      isA<PeopleLoaded>().having((s) => s.people.length, 'people', 3),
      isA<PeopleLoaded>().having((s) => s.loadingMore, 'loadingMore', true),
      isA<PeopleLoaded>().having((s) => s.people.length, 'people', 6),
    ],
    verify: (_) {
      expect(requested.last.queryParameters['page'], '2');
      expect(requested.last.queryParameters['seed'], 'lab12');
    },
  );
}
