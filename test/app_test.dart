import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:people_book/data/dummy_json_api.dart';
import 'package:people_book/data/favourites_db.dart';
import 'package:people_book/data/people_api.dart';
import 'package:people_book/data/settings_store.dart';
import 'package:people_book/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Widget tests of the whole app: real screens, Cubits, SharedPreferences
/// (mocked in memory) and SQLite (FFI, a temp file). Only the network is fake.
void main() {
  late Directory dir;
  late String dbPath;
  final requests = <Uri>[];
  var online = true;

  final api = PeopleApi(
    client: MockClient((request) async {
      requests.add(request.url);
      if (!online) throw http.ClientException('airplane mode');
      return http.Response.bytes(File('test/fixtures/people.json').readAsBytesSync(), 200);
    }),
  );

  final posted = <Map<String, dynamic>>[];
  final dummyJson = DummyJsonApi(
    client: MockClient((request) async {
      posted.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(jsonEncode({'id': 209, ...posted.last}), 201);
    }),
  );

  Future<FavouritesDb> openDb() =>
      FavouritesDb.open(factory: databaseFactoryFfiNoIsolate, path: dbPath);

  Future<Widget> buildApp(WidgetTester tester, FavouritesDb db) async {
    final prefs = await SharedPreferences.getInstance();
    return PeopleBookApp(
      settings: SettingsStore(prefs),
      api: api,
      favourites: db,
      dummyJson: dummyJson,
    );
  }

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('people_book_app');
    dbPath = '${dir.path}/people_book.db';
    requests.clear();
    online = true;
  });

  tearDown(() => dir.delete(recursive: true));

  testWidgets('list → star → favourites with a note, then a full restart offline', (tester) async {
    final db = (await tester.runAsync(openDb))!;
    await tester.pumpWidget(await buildApp(tester, db));
    await tester.pumpAndSettle();

    // The list as in the figure.
    expect(find.text('Douglas Cruz'), findsOneWidget);
    expect(find.text('San Jose, United States · US'), findsOneWidget);
    expect(find.text('Load more (3 shown)'), findsOneWidget);
    final firstSeed = requests.single.queryParameters['seed'];

    // Star two people.
    await tester.tap(find.byTooltip('Add to favourites').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add to favourites').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from favourites'), findsNWidgets(2));

    // Details from a row, then a note.
    await tester.tap(find.text('Douglas Cruz'));
    await tester.pumpAndSettle();
    expect(find.text('douglas.cruz@example.com'), findsOneWidget);
    await tester.tap(find.text('Add a note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Met at the lab');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Met at the lab'), findsOneWidget);
    // Stretch 4: POST to DummyJSON and show the id it returns.
    await tester.tap(find.text('Send to DummyJSON'));
    await tester.pumpAndSettle();
    expect(find.text('DummyJSON answered id 209'), findsOneWidget);
    expect(posted.single['firstName'], 'Douglas');
    expect(posted.single['address']['postalCode'], '20672');
    await tester.scrollUntilVisible(find.text('87.3217, -113.9607'), 200);
    expect(find.text('25 Dec 1974'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Favourites screen: count, newest first, search.
    await tester.tap(find.text('Favourites'));
    await tester.pumpAndSettle();
    expect(find.text('Favourites (2)'), findsOneWidget);
    expect(find.textContaining('“Met at the lab”'), findsOneWidget);
    expect(find.text('Average age 59.0'), findsOneWidget); // (51 + 67) / 2 from SQL
    expect(find.text('US 1'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ibra');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Douglas Cruz'), findsNothing);
    expect(find.text('Ibralina da Mata'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('Douglas Cruz'), findsOneWidget);
    // The submitted search is remembered; tapping it searches again.
    await tester.tap(find.widgetWithText(ActionChip, 'ibra'));
    await tester.pumpAndSettle();
    expect(find.text('Douglas Cruz'), findsNothing);
    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();

    // Full restart with no network: same seed, favourites and note still there.
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
    online = false;
    final reopened = await tester.runAsync(openDb);
    await tester.pumpWidget(await buildApp(tester, reopened!));
    await tester.pumpAndSettle();
    expect(requests.last.queryParameters['seed'], firstSeed);
    expect(find.text('Offline: showing 3 saved people'), findsOneWidget);
    expect(find.text('Douglas Cruz'), findsOneWidget);

    await tester.tap(find.text('Favourites'));
    await tester.pumpAndSettle();
    expect(find.text('Favourites (2)'), findsOneWidget);
    expect(find.textContaining('“Met at the lab”'), findsOneWidget);

    // Swipe to delete.
    await tester.drag(find.text('Ibralina da Mata'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Favourites (1)'), findsOneWidget);
    expect(find.text('Ibralina da Mata'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(reopened.close);
  });

  testWidgets('settings: dark mode and page size survive a restart and reload the list', (tester) async {
    final db = (await tester.runAsync(openDb))!;
    await tester.pumpWidget(await buildApp(tester, db));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark mode'));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.text('Dark mode'))).brightness, Brightness.dark);

    final before = requests.length;
    await tester.tap(find.text('50'));
    await tester.pumpAndSettle();
    expect(requests.length, before + 1, reason: 'changing the page size reloads the list');
    expect(requests.last.queryParameters['results'], '50');

    await tester.tap(find.text('GB'));
    await tester.pumpAndSettle();
    expect(requests.last.queryParameters['nat'], 'gb');

    // Restart.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(await buildApp(tester, db));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.text('People'))).brightness, Brightness.dark);
    expect(requests.last.queryParameters['results'], '50');
    expect(requests.last.queryParameters['nat'], 'gb');

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });

  testWidgets('a failed load shows Retry, which asks again with the same seed', (tester) async {
    online = false;
    final db = (await tester.runAsync(openDb))!;
    await tester.pumpWidget(await buildApp(tester, db));
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Could not reach the server. Check your internet connection.'), findsOneWidget);

    online = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Douglas Cruz'), findsOneWidget);
    expect(requests[0].queryParameters['seed'], requests[1].queryParameters['seed']);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });
}
