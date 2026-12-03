import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/favourites_cubit.dart';
import '../models/person.dart';

/// A star that shows whether [person] is a favourite and toggles it.
class FavouriteStar extends StatelessWidget {
  const FavouriteStar({super.key, required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<FavouritesCubit, FavouritesState, bool>(
      selector: (state) => state is FavouritesLoaded && state.isFavourite(person.uuid),
      builder: (context, saved) => IconButton(
        tooltip: saved ? 'Remove from favourites' : 'Add to favourites',
        icon: Icon(saved ? Icons.star : Icons.star_border),
        color: saved ? Colors.amber.shade700 : null,
        onPressed: () => context.read<FavouritesCubit>().toggle(person),
      ),
    );
  }
}
