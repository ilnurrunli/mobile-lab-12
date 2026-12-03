import 'person.dart';

/// One response of randomuser.me: the people in `results` plus the
/// `info` block that says which seed and page they belong to.
class PeoplePage {
  const PeoplePage({
    required this.people,
    required this.seed,
    required this.page,
  });

  final List<Person> people;
  final String seed;
  final int page;

  factory PeoplePage.fromJson(Map<String, dynamic> json) {
    final results = json['results'] as List<dynamic>;
    final info = json['info'] as Map<String, dynamic>;
    return PeoplePage(
      people: [
        for (final item in results) Person.fromJson(item as Map<String, dynamic>),
      ],
      seed: info['seed'] as String,
      page: info['page'] as int,
    );
  }
}
