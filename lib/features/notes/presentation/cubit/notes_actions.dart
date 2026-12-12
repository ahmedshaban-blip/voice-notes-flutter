part of 'notes_cubit.dart';

mixin _NotesActions on Cubit<NotesState>, _Selectors, _RecordingsActions {
  NotesRepository get store;
  Note? get selectedNote;
  NotesDocument get document;
  void _scheduleSave({bool immediately = false});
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
    emit(
      NotesReady(
        notes: notes,
        collections: collections,
        recordings: kept,
        view: view,
        query: state.query,
        settings: document.settings,
      ),
    );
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
    emit(
      state.copyWith(
        view: view,
        selectedId: keepSelection ? state.selectedId : null,
      ),
    );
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
    emit(
      state.copyWith(
        notes: <Note>[note, ...state.notes],
        selectedId: note.id,
        query: '',
      ),
    );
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
    final mine = state.recordings
        .where((r) => r.noteId == id)
        .toList(growable: false);
    emit(
      state.copyWith(
        notes: notes,
        selectedId: state.selectedId == id ? null : state.selectedId,
        recordings: mine.isEmpty
            ? null
            : state.recordings
                  .where((r) => r.noteId != id)
                  .toList(growable: false),
      ),
    );
    if (mine.isNotEmpty) unawaited(_dropRecordingFiles(mine));
    _scheduleSave(immediately: true);
  }
}
