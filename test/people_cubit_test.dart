import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:people_book/cubit/people_cubit.dart';
import 'package:people_book/data/favourites_db.dart';
import 'package:people_book/data/people_api.dart';
import 'package:people_book/data/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

PeopleApi fixtureApi() => PeopleApi(
      client: MockClient(
        (_) async => http.Response.bytes(File('test/fixtures/people.json').readAsBytesSync(), 200),
      ),
    );

void main() {
  late SettingsStore settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'seed': 'lab12', 'page_size': 3});
    settings = SettingsStore(await SharedPreferences.getInstance());
  });

  blocTest<PeopleCubit, PeopleState>(
    'load() gives PeopleLoading then PeopleLoaded',
    build: () => PeopleCubit(fixtureApi(), settings),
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
    ), settings),
    act: (cubit) async {
      await cubit.load();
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
      expect(requested.last.queryParameters['results'], '3');
    },
  );

  blocTest<PeopleCubit, PeopleState>(
    'refresh() saves a new seed and loads with it',
    build: () => PeopleCubit(fixtureApi(), settings),
    act: (cubit) => cubit.refresh(),
    expect: () => [isA<PeopleLoading>(), isA<PeopleLoaded>()],
    verify: (_) => expect(settings.seed, isNot('lab12')),
  );

  group('offline copy (stretch goal 1)', () {
    late FavouritesDb db;
    var online = true;
    final api = PeopleApi(
      client: MockClient((_) async {
        if (!online) throw http.ClientException('airplane mode');
        return http.Response.bytes(File('test/fixtures/people.json').readAsBytesSync(), 200);
      }),
    );

    setUpAll(sqfliteFfiInit);
    setUp(() async {
      online = true;
      db = await FavouritesDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    });
    tearDown(() => db.close());

    blocTest<PeopleCubit, PeopleState>(
      'when the network fails, the last saved list is shown marked as offline',
      build: () => PeopleCubit(api, settings, db),
      act: (cubit) async {
        await cubit.load(); // online: saved into cached_people
        online = false;
        await cubit.load();
      },
      skip: 2,
      expect: () => [
        isA<PeopleLoading>(),
        isA<PeopleLoaded>()
            .having((s) => s.offline, 'offline', true)
            .having((s) => s.people.length, 'people', 3),
      ],
    );

    blocTest<PeopleCubit, PeopleState>(
      'with no saved list, a failure is still an error with Retry',
      build: () {
        online = false;
        return PeopleCubit(api, settings, db);
      },
      act: (cubit) => cubit.load(),
      expect: () => [isA<PeopleLoading>(), isA<PeopleError>()],
    );
  });
}
