import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/people_cubit.dart';
import '../models/person.dart';
import '../widgets/favourite_star.dart';
import '../widgets/person_tile.dart';
import 'details_screen.dart';
import 'favourites_screen.dart';
import 'settings_screen.dart';

class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('People'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const FavouritesScreen()),
            ),
            child: const Text('Favourites'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
            child: const Text('Settings'),
          ),
        ],
      ),
      body: BlocConsumer<PeopleCubit, PeopleState>(
        listenWhen: (_, current) => current is PeopleLoaded && current.loadMoreError != null,
        listener: (context, state) {
          final message = (state as PeopleLoaded).loadMoreError!;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message)));
        },
        builder: (context, state) => switch (state) {
          PeopleLoading() => const Center(child: CircularProgressIndicator()),
          PeopleError(:final message) => _ErrorView(
              message: message,
              onRetry: () => context.read<PeopleCubit>().load(),
            ),
          PeopleLoaded() => _PeopleList(state: state),
        },
      ),
    );
  }
}

class _PeopleList extends StatelessWidget {
  const _PeopleList({required this.state});

  final PeopleLoaded state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PeopleCubit>();
    final people = state.people;
    return RefreshIndicator(
      onRefresh: cubit.refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: people.length + 1,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          if (index == people.length) {
            return _LoadMoreButton(
              shown: people.length,
              loading: state.loadingMore,
              onPressed: cubit.loadMore,
            );
          }
          final person = people[index];
          return PersonTile(
            person: person,
            trailing: FavouriteStar(person: person),
            onTap: () => openDetails(context, person),
          );
        },
      ),
    );
  }
}

void openDetails(BuildContext context, Person person) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => DetailsScreen(person: person)),
  );
}

class _LoadMoreButton extends StatelessWidget {
  const _LoadMoreButton({required this.shown, required this.loading, required this.onPressed});

  final int shown;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: loading ? null : onPressed,
          child: loading
              ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text('Load more ($shown shown)'),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
