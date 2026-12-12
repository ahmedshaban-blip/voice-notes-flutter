part of 'notes_cubit.dart';

mixin _Selectors on Cubit<NotesState> {
  RecordingsRepository get recordingsRepository;
  bool get isReady => state.status != NotesStatus.loading;

  String get query => state.query;

  AppSettings get settings => state.settings;

  DateTime? get lastSavedAt => state.lastSavedAt;

  String? get saveError => state.saveError;

  List<Collection> get collections =>
      List<Collection>.unmodifiable(state.collections);

  List<Recording> get recordings =>
      List<Recording>.unmodifiable(state.recordings);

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
  }) => recordingsRepository.fileProblem(recording.fileName, text: text);

  CollectionView get view => state.view;

  int get noteCount => state.notes.length;

  List<Note> get notes => List<Note>.unmodifiable(state.notes);

  Collection? collectionById(String? id) {
    if (id == null) return null;
    for (final collection in state.collections) {
      if (collection.id == id) return collection;
    }
    return null;
  }

  String collectionName(String? id) =>
      collectionById(id)?.name ?? 'No collection';

  /// How many notes a given view holds, ignoring the search query.
  int countFor(CollectionView view) {
    switch (view.scope) {
      case CollectionScope.all:
        return state.notes.length;
      case CollectionScope.unfiled:
        return state.notes.where((n) => n.collectionId == null).length;
      case CollectionScope.collection:
        return state.notes
            .where((n) => n.collectionId == view.collectionId)
            .length;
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
}
