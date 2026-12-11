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

/// Holds the notes, the collections, the open collection, the search query, the
/// selection and the preferences, and writes the document back to the store
/// with a short debounce.
///
/// Everything it knows lives in one [NotesState]: a rebuild never sees half of
/// a change.
class NotesCubit extends Cubit<NotesState> {
  NotesCubit({
    required this.store,
    RecordingsRepository? recordings,
  })  : recordingsRepository = recordings ?? FileRecordingsRepository(),
        super(const NotesLoading());

  final NotesRepository store;

  /// Where the audio of a dictation lives. Separate from the notes file so an
  /// older build can still read `notes.json` without meeting audio fields.
  final RecordingsRepository recordingsRepository;

  static const Duration _saveDebounce = Duration(milliseconds: 450);

  bool _disposed = false;
  Timer? _saveTimer;

  bool get isReady => state.status != NotesStatus.loading;
  String get query => state.query;
  AppSettings get settings => state.settings;
  DateTime? get lastSavedAt => state.lastSavedAt;
  String? get saveError => state.saveError;

  List<Collection> get collections => List<Collection>.unmodifiable(state.collections);

  List<Recording> get recordings => List<Recording>.unmodifiable(state.recordings);

  /// Every recording kept for a note, newest first.
  List<Recording> recordingsFor(String noteId) {
    final mine = state.recordings.where((r) => r.noteId == noteId).toList()
      ..sort((a, b) => b.created.compareTo(a.created));
    return mine;
  }

  Recording? latestRecordingFor(String noteId) {
    final mine = recordingsFor(noteId);
    return mine.isEmpty ? null : mine.first;
  }

  /// Absolute path to write a new recording to.
  Future<String> newRecordingPath(String fileName) =>
      recordingsRepository.pathFor(fileName);

  Future<String> pathOf(Recording recording) =>
      recordingsRepository.pathFor(recording.fileName);

  /// Null when the audio is there and readable, or the line to show on the row.
  Future<String?> fileProblem(
    Recording recording, {
    FileProblemText text = const FileProblemText(),
  }) =>
      recordingsRepository.fileProblem(recording.fileName, text: text);

  CollectionView get view => state.view;

  Collection? get openCollection {
    final id = state.view.collectionId;
    if (id == null) return null;
    return collectionById(id);
  }

  Note? get selectedNote {
    final id = state.selectedId;
    if (id == null) return null;
    for (final note in state.notes) {
      if (note.id == id) return note;
    }
    return null;
  }

  int get noteCount => state.notes.length;

  List<Note> get notes => List<Note>.unmodifiable(state.notes);

  String? get firstVisibleId {
    final visible = visibleNotes;
    return visible.isEmpty ? null : visible.first.id;
  }

  Collection? collectionById(String? id) {
    if (id == null) return null;
    for (final collection in state.collections) {
      if (collection.id == id) return collection;
    }
    return null;
  }

  String collectionName(String? id) => collectionById(id)?.name ?? 'No collection';

  /// How many notes a given view holds, ignoring the search query.
  int countFor(CollectionView view) {
    switch (view.scope) {
      case CollectionScope.all:
        return state.notes.length;
      case CollectionScope.unfiled:
        return state.notes.where((n) => n.collectionId == null).length;
      case CollectionScope.collection:
        return state.notes.where((n) => n.collectionId == view.collectionId).length;
    }
  }

  int get unfiledCount => countFor(const CollectionView.unfiled());

  bool _inView(Note note, CollectionView view) {
    switch (view.scope) {
      case CollectionScope.all:
        return true;
      case CollectionScope.unfiled:
        return note.collectionId == null;
      case CollectionScope.collection:
        return note.collectionId == view.collectionId;
    }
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

  Future<void> load() async {
    final document = await store.load();
    final notes = List<Note>.of(document.notes);
    final collections = List<Collection>.of(document.collections);

    // Recordings whose note is gone are stale; their files go too. A note is
    // never dropped because its audio is missing, only the other way round.
    // A broken audio index must never stop the notes from loading.
    var index = const RecordingsIndex();
    try {
      index = await recordingsRepository.load();
    } catch (error) {
      debugPrint('Could not read the recordings index: $error');
    }
    final noteIds = notes.map((n) => n.id).toSet();
    final kept = index.recordings
        .where((r) => noteIds.contains(r.noteId))
        .toList(growable: false);
    final stale = index.recordings
        .where((r) => !noteIds.contains(r.noteId))
        .map((r) => r.fileName)
        .toList(growable: false);
    if (stale.isNotEmpty) {
      await recordingsRepository.deleteFiles(stale);
      await recordingsRepository.save(RecordingsIndex(recordings: kept));
    }

    var view = state.view;
    // A view can only point at a collection that exists.
    if (view.scope == CollectionScope.collection &&
        !collections.any((c) => c.id == view.collectionId)) {
      view = const CollectionView.all();
    }
    emit(NotesReady(
      notes: notes,
      collections: collections,
      recordings: kept,
      view: view,
      query: state.query,
      settings: document.settings,
    ));
  }

  void select(String? id) {
    if (state.selectedId == id) return;
    emit(state.copyWith(selectedId: id));
  }

  void setQuery(String value) {
    if (state.query == value) return;
    emit(state.copyWith(query: value));
  }

  /// Opens a collection (or All notes, or the notes with no collection). The
  /// open note is kept if it still belongs to what is on screen.
  void openView(CollectionView view) {
    if (state.view == view) return;
    final selected = selectedNote;
    final keepSelection = selected != null && _inView(selected, view);
    emit(state.copyWith(
      view: view,
      selectedId: keepSelection ? state.selectedId : null,
    ));
  }

  Collection createCollection(String name) {
    final trimmed = name.trim();
    final now = DateTime.now();
    final collection = Collection(
      id: newCollectionId(),
      name: trimmed.isEmpty ? 'Untitled' : trimmed,
      created: now,
    );
    emit(state.copyWith(
      collections: <Collection>[...state.collections, collection],
    ));
    _scheduleSave(immediately: true);
    return collection;
  }

  void renameCollection(String id, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final index = state.collections.indexWhere((c) => c.id == id);
    if (index < 0) return;
    if (state.collections[index].name == trimmed) return;
    final next = List<Collection>.of(state.collections)
      ..[index] = state.collections[index].copyWith(name: trimmed);
    emit(state.copyWith(collections: next));
    _scheduleSave(immediately: true);
  }

  /// Removes the collection. Its notes are never deleted: they lose the
  /// reference and show up under "No collection".
  void deleteCollection(String id) {
    if (collectionById(id) == null) return;
    final collections =
        state.collections.where((c) => c.id != id).toList(growable: false);
    final notes = state.notes
        .map((note) =>
            note.collectionId == id ? note.copyWith(collectionId: null) : note)
        .toList(growable: false);
    final view = state.view.collectionId == id
        ? const CollectionView.all()
        : state.view;
    emit(state.copyWith(collections: collections, notes: notes, view: view));
    _scheduleSave(immediately: true);
  }

  /// Moves a note into a collection, or out of every collection when [id] is
  /// null.
  void moveNoteToCollection(String noteId, String? id) {
    if (id != null && collectionById(id) == null) return;
    final index = state.notes.indexWhere((n) => n.id == noteId);
    if (index < 0) return;
    if (state.notes[index].collectionId == id) return;
    final next = List<Note>.of(state.notes)
      ..[index] = state.notes[index].copyWith(
        collectionId: id,
        updated: DateTime.now(),
      );
    emit(state.copyWith(notes: next));
    _scheduleSave(immediately: true);
  }

  /// Creates a note in the open collection. In All notes and in the notes with
  /// no collection it is created without a collection.
  Note createNote() {
    final now = DateTime.now();
    final collectionId = state.view.scope == CollectionScope.collection
        ? state.view.collectionId
        : null;
    final note = Note(
      id: newNoteId(),
      collectionId: collectionId,
      created: now,
      updated: now,
    );
    emit(state.copyWith(
      notes: <Note>[note, ...state.notes],
      selectedId: note.id,
      query: '',
    ));
    _scheduleSave(immediately: true);
    return note;
  }

  void editNote(String id, {String? title, String? body}) {
    final index = state.notes.indexWhere((n) => n.id == id);
    if (index < 0) return;
    final current = state.notes[index];
    if (title == current.title && body == current.body) return;
    final next = List<Note>.of(state.notes)
      ..[index] = current.copyWith(
        title: title,
        body: body,
        updated: DateTime.now(),
      );
    emit(state.copyWith(notes: next));
    _scheduleSave();
  }

  void togglePin(String id) {
    final index = state.notes.indexWhere((n) => n.id == id);
    if (index < 0) return;
    final current = state.notes[index];
    final next = List<Note>.of(state.notes)
      ..[index] = current.copyWith(
        pinned: !current.pinned,
        updated: DateTime.now(),
      );
    emit(state.copyWith(notes: next));
    _scheduleSave(immediately: true);
  }

  void deleteNote(String id) {
    final notes = state.notes.where((n) => n.id != id).toList(growable: false);
    final mine =
        state.recordings.where((r) => r.noteId == id).toList(growable: false);
    emit(state.copyWith(
      notes: notes,
      selectedId: state.selectedId == id ? null : state.selectedId,
      recordings: mine.isEmpty
          ? null
          : state.recordings.where((r) => r.noteId != id).toList(growable: false),
    ));
    if (mine.isNotEmpty) unawaited(_dropRecordingFiles(mine));
    _scheduleSave(immediately: true);
  }

  /// Adds a finished recording to the index and writes it down straight away:
  /// a crash right after a dictation must not orphan the audio.
  Future<void> addRecording(Recording recording) async {
    emit(state.copyWith(
      recordings: <Recording>[...state.recordings, recording],
    ));
    await recordingsRepository
        .save(RecordingsIndex(recordings: state.recordings));
  }

  Future<void> removeRecording(String id) async {
    final mine =
        state.recordings.where((r) => r.id == id).toList(growable: false);
    if (mine.isEmpty) return;
    emit(state.copyWith(
      recordings: state.recordings.where((r) => r.id != id).toList(growable: false),
    ));
    await recordingsRepository.deleteFiles(mine.map((r) => r.fileName));
    await recordingsRepository
        .save(RecordingsIndex(recordings: state.recordings));
  }

  Future<void> _dropRecordingFiles(List<Recording> gone) async {
    await recordingsRepository.deleteFiles(gone.map((r) => r.fileName));
    await recordingsRepository
        .save(RecordingsIndex(recordings: state.recordings));
  }

  /// Merges notes from a backup file. Notes whose id is already present are
  /// skipped, matching how the web version restores. Returns how many landed.
  int importNotes(Iterable<Note> incoming) =>
      importDocument(NotesDocument(notes: List<Note>.of(incoming)));

  /// Merges a whole document from a backup: collections first, then notes.
  /// Anything whose id is already here is skipped, and a note pointing at a
  /// collection the file did not bring loses the reference instead of the note.
  int importDocument(NotesDocument incoming) {
    final knownCollections = state.collections.map((c) => c.id).toSet();
    final addedCollections = <Collection>[];
    for (final collection in incoming.collections) {
      if (knownCollections.contains(collection.id)) continue;
      knownCollections.add(collection.id);
      addedCollections.add(collection);
    }

    final existing = state.notes.map((n) => n.id).toSet();
    final addedNotes = <Note>[];
    for (final note in incoming.notes) {
      if (existing.contains(note.id)) continue;
      existing.add(note.id);
      final collectionId = note.collectionId;
      addedNotes.add(
        collectionId != null && knownCollections.contains(collectionId)
            ? note
            : note.copyWith(collectionId: null),
      );
    }

    if (addedCollections.isEmpty && addedNotes.isEmpty) return 0;

    emit(state.copyWith(
      collections: addedCollections.isEmpty
          ? null
          : <Collection>[...state.collections, ...addedCollections],
      notes: addedNotes.isEmpty ? null : <Note>[...addedNotes, ...state.notes],
    ));
    _scheduleSave(immediately: true);
    return addedNotes.length;
  }

  /// The recordings index as it is on disk, so a backup can pack it with the
  /// notes.
  RecordingsIndex get recordingsIndex =>
      RecordingsIndex(recordings: state.recordings);

  /// Adds the clips a restore brought back. A clip is kept only when its note
  /// is here, and a clip already in the index (or a file already listed) is
  /// skipped, so restoring the same file twice does not double the rows.
  Future<int> importRecordings(Iterable<Recording> incoming) async {
    final knownIds = state.recordings.map((r) => r.id).toSet();
    final knownFiles = state.recordings.map((r) => r.fileName).toSet();
    final noteIds = state.notes.map((n) => n.id).toSet();
    final added = <Recording>[];
    for (final recording in incoming) {
      if (!noteIds.contains(recording.noteId)) continue;
      if (!knownIds.add(recording.id)) continue;
      if (!knownFiles.add(recording.fileName)) continue;
      added.add(recording);
    }
    if (added.isEmpty) return 0;
    emit(state.copyWith(
      recordings: <Recording>[...state.recordings, ...added],
    ));
    await recordingsRepository
        .save(RecordingsIndex(recordings: state.recordings));
    return added.length;
  }

  void setLocale(String localeId) {
    if (state.settings.localeId == localeId) return;
    emit(state.copyWith(settings: state.settings.copyWith(localeId: localeId)));
    _scheduleSave(immediately: true);
  }

  /// The interface language, or null to follow the phone.
  Locale? get uiLocale => switch (state.settings.uiLanguageName) {
        'ar' => const Locale('ar'),
        'en' => const Locale('en'),
        _ => null,
      };

  void setUiLanguage(String name) {
    if (state.settings.uiLanguageName == name) return;
    emit(state.copyWith(
      settings: state.settings.copyWith(uiLanguageName: name),
    ));
    _scheduleSave(immediately: true);
  }

  void setThemeMode(ThemeMode mode) {
    final name = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    if (state.settings.themeModeName == name) return;
    emit(state.copyWith(
      settings: state.settings.copyWith(themeModeName: name),
    ));
    _scheduleSave(immediately: true);
  }

  ThemeMode get themeMode => switch (state.settings.themeModeName) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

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
