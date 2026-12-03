import 'package:flutter/material.dart';

import '../models/person.dart';
import 'person_avatar.dart';

class PersonTile extends StatelessWidget {
  const PersonTile({super.key, required this.person, this.onTap, this.trailing});

  final Person person;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: PersonAvatar(url: person.thumbnail),
      title: Text(person.fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(
        [
          '${person.city}, ${person.country} · ${person.nat}',
          if (person.note case final note?) '“$note”',
        ].join('\n'),
      ),
      isThreeLine: person.note != null,
      trailing: trailing,
      onTap: onTap,
    );
  }
}
