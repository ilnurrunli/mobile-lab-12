import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cubit/people_cubit.dart';
import 'cubit/settings_cubit.dart';
import 'data/people_api.dart';
import 'data/settings_store.dart';
import 'screens/people_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(PeopleBookApp(settings: SettingsStore(prefs), api: PeopleApi()));
}

class PeopleBookApp extends StatelessWidget {
  const PeopleBookApp({super.key, required this.settings, required this.api});

  final SettingsStore settings;
  final PeopleApi api;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: api),
        RepositoryProvider.value(value: settings),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (context) => SettingsCubit(context.read<SettingsStore>())),
          BlocProvider(
            create: (context) =>
                PeopleCubit(context.read<PeopleApi>(), context.read<SettingsStore>())..load(),
          ),
        ],
        child: BlocListener<SettingsCubit, Settings>(
          // Page size, nationalities or a reset (new seed) reload the list.
          listener: (context, _) => context.read<PeopleCubit>().onSettingsChanged(),
          child: BlocBuilder<SettingsCubit, Settings>(
            buildWhen: (previous, current) => previous.darkMode != current.darkMode,
            builder: (context, settings) => MaterialApp(
              title: 'People Book',
              debugShowCheckedModeBanner: false,
              theme: ThemeData(colorSchemeSeed: Colors.teal),
              darkTheme: ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.dark),
              themeMode: settings.darkMode ? ThemeMode.dark : ThemeMode.light,
              home: const PeopleScreen(),
            ),
          ),
        ),
      ),
    );
  }
}
