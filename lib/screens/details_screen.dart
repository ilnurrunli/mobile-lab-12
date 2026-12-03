import 'package:flutter/material.dart';

import '../models/person.dart';
import '../widgets/favourite_star.dart';
import '../widgets/person_avatar.dart';

/// Everything comes from the [Person] that the list already loaded:
/// no second request and no DetailsCubit.
class DetailsScreen extends StatelessWidget {
  const DetailsScreen({super.key, required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(person.firstName),
        actions: [FavouriteStar(person: person)],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        children: [
          Center(child: PersonAvatar(url: person.picture, radius: 64)),
          const SizedBox(height: 16),
          Text(person.fullName, style: text.headlineSmall, textAlign: TextAlign.center),
          Text(person.nat, style: text.labelLarge, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.email_outlined),
            title: Text(person.email),
            subtitle: const Text('Email'),
          ),
          ListTile(
            leading: const Icon(Icons.phone_outlined),
            title: Text(person.phone),
            subtitle: const Text('Phone'),
          ),
          ListTile(
            leading: const Icon(Icons.home_outlined),
            title: Text('${person.city}, ${person.country}'),
            subtitle: Text('Postcode ${person.postcode}'),
          ),
          ListTile(
            leading: const Icon(Icons.cake_outlined),
            title: Text(formatDate(person.birthday)),
            subtitle: Text('Birthday · ${person.age} years old'),
          ),
          ListTile(
            leading: const Icon(Icons.place_outlined),
            title: Text('${person.latitude.toStringAsFixed(4)}, ${person.longitude.toStringAsFixed(4)}'),
            subtitle: const Text('Coordinates'),
          ),
          if (person.idValue case final id?)
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(id),
              subtitle: const Text('ID'),
            ),
        ],
      ),
    );
  }
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String formatDate(DateTime date) {
  final d = date.toLocal();
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}
