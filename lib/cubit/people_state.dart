import '../models/person.dart';

sealed class PeopleState {
  const PeopleState();
}

final class PeopleLoading extends PeopleState {
  const PeopleLoading();
}

final class PeopleError extends PeopleState {
  const PeopleError(this.message);
  final String message;
}

final class PeopleLoaded extends PeopleState {
  const PeopleLoaded(
    this.people, {
    required this.seed,
    required this.page,
    this.loadingMore = false,
    this.loadMoreError,
  });

  final List<Person> people;
  final String seed;
  final int page;
  final bool loadingMore;

  /// Set once when Load more failed; the list itself stays as it was.
  final String? loadMoreError;
}
