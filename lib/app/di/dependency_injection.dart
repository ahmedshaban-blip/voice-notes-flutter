import 'package:get_it/get_it.dart';

import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/notes/domain/repositories/notes_repository.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/domain/repositories/recordings_repository.dart';

/// The composition root.
///
/// Registered in the order the brief asks for: storage first, then what reads
/// it, then the repository contracts, then the cubit. Widgets receive their
/// dependencies through constructors from here; nothing inside a cubit, a
/// repository or a widget body reaches into the locator.
///
/// The parameters exist for tests and for the screenshot harness, which build
/// the same graph with in-memory stores. Passing one replaces that registration
/// and nothing else.
final GetIt getIt = GetIt.instance;

Future<void> configureDependencies({
  NotesRepository? notes,
  RecordingsRepository? recordings,
  bool reset = false,
}) async {
  if (reset) await getIt.reset();

  getIt
    ..registerLazySingleton<NotesRepository>(
      () => notes ?? FileNotesRepository(),
    )
    ..registerLazySingleton<RecordingsRepository>(
      () => recordings ?? FileRecordingsRepository(),
    )
    ..registerLazySingleton<NotesCubit>(
      () => NotesCubit(
        store: getIt<NotesRepository>(),
        recordingsRepository: getIt<RecordingsRepository>(),
      ),
    );
}
