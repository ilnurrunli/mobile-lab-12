import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/favourites_cubit.dart';
import '../models/favourite_stats.dart';
import '../widgets/person_tile.dart';
import 'people_screen.dart' show openDetails;

/// Reads only from SQLite, so it works in airplane mode.
class FavouritesScreen extends StatefulWidget {
  const FavouritesScreen({super.key});

  @override
  State<FavouritesScreen> createState() => _FavouritesScreenState();
}

class _FavouritesScreenState extends State<FavouritesScreen> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    final state = context.read<FavouritesCubit>().state;
    _search = TextEditingController(text: state is FavouritesLoaded ? state.query : '');
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<FavouritesCubit>();
    return BlocBuilder<FavouritesCubit, FavouritesState>(
      builder: (context, state) => Scaffold(
        appBar: AppBar(
          title: Text(switch (state) {
            FavouritesLoaded(:final count) => 'Favourites ($count)',
            _ => 'Favourites',
          }),
        ),
        body: switch (state) {
          FavouritesLoading() => const Center(child: CircularProgressIndicator()),
          FavouritesError(:final message) => Center(child: Text(message)),
          FavouritesLoaded() => Column(
              children: [
                if (state.count > 0) _StatsCard(stats: state.stats),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: TextField(
                    controller: _search,
                    decoration: InputDecoration(
                      hintText: 'Search by first or last name',
                      prefixIcon: const Icon(Icons.search),
                      border: const OutlineInputBorder(),
                      isDense: true,
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear',
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _search.clear();
                                cubit.search('');
                              },
                            ),
                    ),
                    textInputAction: TextInputAction.search,
                    onChanged: cubit.search,
                    onSubmitted: cubit.saveSearch,
                  ),
                ),
                if (state.recentSearches.isNotEmpty)
                  _RecentSearches(
                    searches: state.recentSearches,
                    onTap: (text) {
                      _search.text = text;
                      cubit.saveSearch(text);
                    },
                  ),
                Expanded(child: _FavouritesList(state: state)),
              ],
            ),
        },
      ),
    );
  }
}

class _RecentSearches extends StatelessWidget {
  const _RecentSearches({required this.searches, required this.onTap});

  final List<String> searches;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final text in searches)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ActionChip(
                avatar: const Icon(Icons.history, size: 16),
                label: Text(text),
                visualDensity: VisualDensity.compact,
                onPressed: () => onTap(text),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.stats});

  final FavouriteStats stats;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final average = stats.averageAge;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.insights_outlined, size: 20),
                const SizedBox(width: 8),
                Text('Statistics', style: text.titleSmall),
                const Spacer(),
                if (average != null)
                  Text('Average age ${average.toStringAsFixed(1)}', style: text.bodyMedium),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final group in stats.perNationality)
                  Chip(
                    label: Text('${group.nat} ${group.count}'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FavouritesList extends StatelessWidget {
  const _FavouritesList({required this.state});

  final FavouritesLoaded state;

  @override
  Widget build(BuildContext context) {
    if (state.people.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            state.query.isEmpty
                ? 'No favourites yet. Tap the star next to a person to save them here.'
                : 'Nobody called "${state.query}" in your favourites.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.separated(
      itemCount: state.people.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final person = state.people[index];
        return Dismissible(
          key: ValueKey(person.uuid),
          direction: DismissDirection.endToStart,
          background: Container(
            color: Theme.of(context).colorScheme.errorContainer,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: const Icon(Icons.delete_outline),
          ),
          onDismissed: (_) {
            context.read<FavouritesCubit>().remove(person.uuid);
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text('Removed ${person.fullName}')));
          },
          child: PersonTile(
            person: person,
            onTap: () => openDetails(context, person),
          ),
        );
      },
    );
  }
}
