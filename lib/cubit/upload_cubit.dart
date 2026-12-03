import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/dummy_json_api.dart';
import '../data/people_api.dart' show ApiException;
import '../models/person.dart';

sealed class UploadState {
  const UploadState();
}

final class UploadIdle extends UploadState {
  const UploadIdle();
}

final class UploadSending extends UploadState {
  const UploadSending();
}

final class UploadSent extends UploadState {
  const UploadSent(this.id);
  final int id;
}

final class UploadFailed extends UploadState {
  const UploadFailed(this.message);
  final String message;
}

/// Sends one favourite to DummyJSON with POST (stretch goal 4).
class UploadCubit extends Cubit<UploadState> {
  UploadCubit(this._api) : super(const UploadIdle());
  final DummyJsonApi _api;

  Future<void> send(Person person) async {
    if (state is UploadSending) return;
    emit(const UploadSending());
    try {
      final id = await _api.addUser(person);
      if (!isClosed) emit(UploadSent(id));
    } on ApiException catch (e) {
      if (!isClosed) emit(UploadFailed(e.message));
    }
  }
}
