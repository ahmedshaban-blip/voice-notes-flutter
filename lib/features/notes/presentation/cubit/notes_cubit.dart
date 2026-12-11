import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/notes/domain/repositories/notes_repository.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';
import 'package:voicenotesflutter/features/recordings/data/recordings_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/recordings/domain/repositories/recordings_repository.dart';

part 'selectors.dart';
part 'collections_actions.dart';
part 'recordings_actions.dart';
part 'notes_actions.dart';
part 'import_actions.dart';
part 'settings_actions.dart';

/// Holds the notes, the collections, the open collection, the search query, the
/// selection and the preferences, and writes the document back to the store
/// with a short debounce.
///
/// Everything it knows lives in one [NotesState]: a rebuild never sees half of
/// a change.
class NotesCubit extends Cubit<NotesState> with _Selectors, _CollectionsActions, _RecordingsActions, _NotesActions, _ImportActions, _SettingsActions {
  NotesCubit({
    required this.store,
    RecordingsRepository? recordings,
  })  : recordingsRepository = recordings ?? FileRecordingsRepository(),
        super(const NotesLoading());

  @override
  final NotesRepository store;

  @override
  /// Where the audio of a dictation lives. Separate from the notes file so an
  /// older build can still read `notes.json` without meeting audio fields.
  final RecordingsRepository recordingsRepository;

  static const Duration _saveDebounce = Duration(milliseconds: 450);

  bool _disposed = false;

  Timer? _saveTimer;

  Collection? get openCollection {
    final id = state.view.collectionId;
    if (id == null) return null;
    return collectionById(id);
  }

  @override
  Note? get selectedNote {
    final id = state.selectedId;
    if (id == null) return null;
    for (final note in state.notes) {
      if (note.id == id) return note;
    }
    return null;
  }

  String? get firstVisibleId {
    final visible = visibleNotes;
    return visible.isEmpty ? null : visible.first.id;
  }

  /// The notes the list shows: the open collection first, then the search
  /// query, pinned first and most recently edited after that.
  List<Note> get visibleNotes {
    final needle = normalizeForSearch(state.query);
    final matched = state.notes.where((note) {
      if (!_inView(note, state.view)) return false;
      if (needle.isEmpty) return true;
      return normalizeForSearch('${note.title} ${note.body}').contains(needle);
    }).toList();
    matched.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updated.compareTo(a.updated);
    });
    return matched;
  }

  @override
  NotesDocument get document => NotesDocument(
        notes: state.notes,
        collections: state.collections,
        settings: state.settings,
      );

  /// Writes immediately; used before the app goes to the background and by
  /// the backup flow.
  Future<void> flush() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    await _persist();
    await recordingsRepository
        .save(RecordingsIndex(recordings: state.recordings));
  }

  @override
  void _scheduleSave({bool immediately = false}) {
    _saveTimer?.cancel();
    if (immediately) {
      unawaited(_persist());
      return;
    }
    _saveTimer = Timer(_saveDebounce, () => unawaited(_persist()));
  }

  Future<void> _persist() async {
    try {
      await store.save(document);
      if (!_disposed) {
        emit(state.copyWith(
          status: NotesStatus.ready,
          lastSavedAt: DateTime.now(),
          saveError: null,
        ));
      }
    } catch (error) {
      if (!_disposed) {
        emit(state.copyWith(
          status: NotesStatus.error,
          saveError: 'Could not save: $error',
        ));
      }
    }
  }

  @override
  Future<void> close() async {
    _disposed = true;
    _saveTimer?.cancel();
    // Best effort: the last edits should not be lost when the page closes.
    unawaited(store.save(document));
    return super.close();
  }
}
