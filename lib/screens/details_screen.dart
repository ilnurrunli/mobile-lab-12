import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/favourites_cubit.dart';
import '../cubit/upload_cubit.dart';
import '../data/dummy_json_api.dart';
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
          _NoteTile(person: person),
          BlocProvider(
            create: (context) => UploadCubit(context.read<DummyJsonApi>()),
            child: _SendTile(person: person),
          ),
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

/// Only favourites can have a note: it lives in their database row.
class _NoteTile extends StatelessWidget {
  const _NoteTile({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<FavouritesCubit, FavouritesState, (bool, String?)>(
      selector: (state) => state is FavouritesLoaded
          ? (state.isFavourite(person.uuid), state.noteFor(person.uuid))
          : (false, null),
      builder: (context, value) {
        final (saved, note) = value;
        if (!saved) return const SizedBox.shrink();
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: ListTile(
            leading: const Icon(Icons.sticky_note_2_outlined),
            title: Text(note ?? 'Add a note'),
            subtitle: const Text('Your note'),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () async {
              final cubit = context.read<FavouritesCubit>();
              final result = await showDialog<String>(
                context: context,
                builder: (_) => _NoteDialog(initial: note ?? ''),
              );
              if (result != null) await cubit.updateNote(person.uuid, result);
            },
          ),
        );
      },
    );
  }
}

/// Stretch goal 4: POST this favourite to DummyJSON and show the id it gives.
class _SendTile extends StatelessWidget {
  const _SendTile({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final saved = context.select<FavouritesCubit, bool>(
      (cubit) => switch (cubit.state) {
        FavouritesLoaded state => state.isFavourite(person.uuid),
        _ => false,
      },
    );
    if (!saved) return const SizedBox.shrink();
    return BlocBuilder<UploadCubit, UploadState>(
      builder: (context, state) {
        void send() => context.read<UploadCubit>().send(person);
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: switch (state) {
            UploadIdle() => ListTile(
                leading: const Icon(Icons.cloud_upload_outlined),
                title: const Text('Send to DummyJSON'),
                subtitle: const Text('POST /users/add with this person as JSON'),
                onTap: send,
              ),
            UploadSending() => const ListTile(
                leading: Icon(Icons.cloud_upload_outlined),
                title: Text('Sending…'),
                trailing: SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            UploadSent(:final id) => ListTile(
                leading: const Icon(Icons.cloud_done_outlined),
                title: Text('DummyJSON answered id $id'),
                subtitle: Text('Not really stored: GET /users/$id answers 404'),
              ),
            UploadFailed(:final message) => ListTile(
                leading: const Icon(Icons.error_outline),
                title: Text(message),
                subtitle: const Text('Tap to try again'),
                onTap: send,
              ),
          },
        );
      },
    );
  }
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.initial});

  final String initial;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Note'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 200,
        maxLines: 3,
        decoration: const InputDecoration(hintText: 'e.g. Met at the conference'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String formatDate(DateTime date) {
  final d = date.toLocal();
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}
