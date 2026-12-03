import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'cubit/people_cubit.dart';
import 'data/people_api.dart';
import 'screens/people_screen.dart';

void main() {
  runApp(PeopleBookApp(api: PeopleApi()));
}

class PeopleBookApp extends StatelessWidget {
  const PeopleBookApp({super.key, required this.api});

  final PeopleApi api;

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider.value(
      value: api,
      child: BlocProvider(
        create: (context) => PeopleCubit(context.read<PeopleApi>())..load(),
        child: MaterialApp(
          title: 'People Book',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(colorSchemeSeed: Colors.teal),
          darkTheme: ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.dark),
          home: const PeopleScreen(),
        ),
      ),
    );
  }
}
