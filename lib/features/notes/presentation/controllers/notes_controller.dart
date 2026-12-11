import 'dart:async';


import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/features/notes/domain/repositories/notes_repository.dart';
import 'package:voicenotesflutter/features/recordings/domain/repositories/recordings_repository.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/features/recordings/data/recordings_repository_impl.dart';

/// Holds the notes, the collections, the open collection, the search query, the
/// selection and the preferences, and writes the document back to the store
/// with a short debounce.
class NotesController extends ChangeNotifier {
  NotesController({required this.store, RecordingsRepository? recordings})
      : recordingsRepository = recordings ?? FileRecordingsRepository();

  final NotesRepository store;

  /// Where the audio of a dictation lives. Separate from the notes file so an
  /// older build can still read `notes.json` without meeting audio fields.
  final RecordingsRepository recordingsRepository;

  static const Duration _saveDebounce = Duration(milliseconds: 450);

  List<Note> _notes = const <Note>[];
  List<Collection> _collections = const <Collection>[];
  List<Recording> _recordings = const <Recording>[];
  CollectionView _view = const CollectionView.all();
  String _query = '';
  String? _selectedId;
  AppSettings _settings = const AppSettings();
  DateTime? _lastSavedAt;
  String? _saveError;
  bool _ready = false;
  bool _disposed = false;
  Timer? _saveTimer;

  bool get isReady => _ready;
  String get query => _query;
  AppSettings get settings => _settings;
  DateTime? get lastSavedAt => _lastSavedAt;
  String? get saveError => _saveError;

  List<Collection> get collections => List<Collection>.unmodifiable(_collections);

  List<Recording> get recordings => List<Recording>.unmodifiable(_recordings);

  /// Every recording kept for a note, newest first.
  List<Recording> recordingsFor(String noteId) {
    final mine = _recordings.where((r) => r.noteId == noteId).toList()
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
  CollectionView get view => _view;

  Collection? get openCollection {
    final id = _view.collectionId;
    if (id == null) return null;
    for (final collection in _collections) {
      if (collection.id == id) return collection;
    }
    return null;
  }

  Note? get selectedNote {
    final id = _selectedId;
    if (id == null) return null;
    for (final note in _notes) {
      if (note.id == id) return note;
    }
    return null;
  }

  int get noteCount => _notes.length;

  List<Note> get notes => List<Note>.unmodifiable(_notes);

  String? get firstVisibleId {
    final visible = visibleNotes;
    return visible.isEmpty ? null : visible.first.id;
  }

  Collection? collectionById(String? id) {
    if (id == null) return null;
    for (final collection in _collections) {
      if (collection.id == id) return collection;
    }
    return null;
  }

  String collectionName(String? id) => collectionById(id)?.name ?? 'No collection';

  /// How many notes a given view holds, ignoring the search query.
  int countFor(CollectionView view) {
    switch (view.scope) {
      case CollectionScope.all:
        return _notes.length;
      case CollectionScope.unfiled:
        return _notes.where((n) => n.collectionId == null).length;
      case CollectionScope.collection:
        return _notes.where((n) => n.collectionId == view.collectionId).length;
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
    final needle = normalizeForSearch(_query);
    final matched = _notes.where((note) {
      if (!_inView(note, _view)) return false;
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
    _notes = List<Note>.of(document.notes);
    _collections = List<Collection>.of(document.collections);
    _settings = document.settings;

    // Recordings whose note is gone are stale; their files go too. A note is
    // never dropped because its audio is missing, only the other way round.
    // A broken audio index must never stop the notes from loading.
    var index = const RecordingsIndex();
    try {
      index = await recordingsRepository.load();
    } catch (error) {
      debugPrint('Could not read the recordings index: $error');
    }
    final noteIds = _notes.map((n) => n.id).toSet();
    final kept = index.recordings
        .where((r) => noteIds.contains(r.noteId))
        .toList(growable: false);
    final stale = index.recordings
        .where((r) => !noteIds.contains(r.noteId))
        .map((r) => r.fileName)
        .toList(growable: false);
    _recordings = kept;
    if (stale.isNotEmpty) {
      await recordingsRepository.deleteFiles(stale);
      await recordingsRepository.save(RecordingsIndex(recordings: kept));
    }
    // A view can only point at a collection that exists.
    if (_view.scope == CollectionScope.collection &&
        collectionById(_view.collectionId) == null) {
      _view = const CollectionView.all();
    }
    _ready = true;
    notifyListeners();
  }

  void select(String? id) {
    if (_selectedId == id) return;
    _selectedId = id;
    notifyListeners();
  }

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    notifyListeners();
  }

  /// Opens a collection (or All notes, or the notes with no collection). The
  /// open note is kept if it still belongs to what is on screen.
  void openView(CollectionView view) {
    if (_view == view) return;
    _view = view;
    final selected = selectedNote;
    if (selected != null && !_inView(selected, view)) {
      _selectedId = null;
    }
    notifyListeners();
  }

  Collection createCollection(String name) {
    final trimmed = name.trim();
    final now = DateTime.now();
    final collection = Collection(
      id: newCollectionId(),
      name: trimmed.isEmpty ? 'Untitled' : trimmed,
      created: now,
    );
    _collections = <Collection>[..._collections, collection];
    _scheduleSave(immediately: true);
    notifyListeners();
    return collection;
  }

  void renameCollection(String id, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final index = _collections.indexWhere((c) => c.id == id);
    if (index < 0) return;
    if (_collections[index].name == trimmed) return;
    _collections = List<Collection>.of(_collections)
      ..[index] = _collections[index].copyWith(name: trimmed);
    _scheduleSave(immediately: true);
    notifyListeners();
  }

  /// Removes the collection. Its notes are never deleted: they lose the
  /// reference and show up under "No collection".
  void deleteCollection(String id) {
    if (collectionById(id) == null) return;
    _collections = _collections.where((c) => c.id != id).toList(growable: false);
    _notes = _notes
        .map((note) => note.collectionId == id
            ? note.copyWith(collectionId: null)
            : note)
        .toList(growable: false);
    if (_view.collectionId == id) _view = const CollectionView.all();
    _scheduleSave(immediately: true);
    notifyListeners();
  }

  /// Moves a note into a collection, or out of every collection when [id] is
  /// null.
  void moveNoteToCollection(String noteId, String? id) {
    if (id != null && collectionById(id) == null) return;
    final index = _notes.indexWhere((n) => n.id == noteId);
    if (index < 0) return;
    if (_notes[index].collectionId == id) return;
    _notes = List<Note>.of(_notes)
      ..[index] = _notes[index].copyWith(
        collectionId: id,
        updated: DateTime.now(),
      );
    _scheduleSave(immediately: true);
    notifyListeners();
  }

  /// Creates a note in the open collection. In All notes and in the notes with
  /// no collection it is created without a collection.
  Note createNote() {
    final now = DateTime.now();
    final collectionId = _view.scope == CollectionScope.collection
        ? _view.collectionId
        : null;
    final note = Note(
      id: newNoteId(),
      collectionId: collectionId,
      created: now,
      updated: now,
    );
    _notes = <Note>[note, ..._notes];
    _selectedId = note.id;
    _query = '';
    _scheduleSave(immediately: true);
    notifyListeners();
    return note;
  }

  void editNote(String id, {String? title, String? body}) {
    final index = _notes.indexWhere((n) => n.id == id);
    if (index < 0) return;
    final current = _notes[index];
    if (title == current.title && body == current.body) return;
    _notes = List<Note>.of(_notes)
      ..[index] = current.copyWith(
        title: title,
        body: body,
        updated: DateTime.now(),
      );
    _scheduleSave();
    notifyListeners();
  }

  void togglePin(String id) {
    final index = _notes.indexWhere((n) => n.id == id);
    if (index < 0) return;
    final current = _notes[index];
    _notes = List<Note>.of(_notes)
      ..[index] = current.copyWith(
        pinned: !current.pinned,
        updated: DateTime.now(),
      );
    _scheduleSave(immediately: true);
    notifyListeners();
  }

  void deleteNote(String id) {
    _notes = _notes.where((n) => n.id != id).toList(growable: false);
    if (_selectedId == id) _selectedId = null;
    final mine = _recordings.where((r) => r.noteId == id).toList(growable: false);
    if (mine.isNotEmpty) {
      _recordings =
          _recordings.where((r) => r.noteId != id).toList(growable: false);
      unawaited(_dropRecordingFiles(mine));
    }
    _scheduleSave(immediately: true);
    notifyListeners();
  }

  /// Adds a finished recording to the index and writes it down straight away:
  /// a crash right after a dictation must not orphan the audio.
  Future<void> addRecording(Recording recording) async {
    _recordings = <Recording>[..._recordings, recording];
    notifyListeners();
    await recordingsRepository
        .save(RecordingsIndex(recordings: _recordings));
  }

  Future<void> removeRecording(String id) async {
    final mine = _recordings.where((r) => r.id == id).toList(growable: false);
    if (mine.isEmpty) return;
    _recordings = _recordings.where((r) => r.id != id).toList(growable: false);
    notifyListeners();
    await recordingsRepository.deleteFiles(mine.map((r) => r.fileName));
    await recordingsRepository
        .save(RecordingsIndex(recordings: _recordings));
  }

  Future<void> _dropRecordingFiles(List<Recording> gone) async {
    await recordingsRepository.deleteFiles(gone.map((r) => r.fileName));
    await recordingsRepository
        .save(RecordingsIndex(recordings: _recordings));
  }

  /// Merges notes from a backup file. Notes whose id is already present are
  /// skipped, matching how the web version restores. Returns how many landed.
  int importNotes(Iterable<Note> incoming) =>
      importDocument(NotesDocument(notes: List<Note>.of(incoming)));

  /// Merges a whole document from a backup: collections first, then notes.
  /// Anything whose id is already here is skipped, and a note pointing at a
  /// collection the file did not bring loses the reference instead of the note.
  int importDocument(NotesDocument incoming) {
    final knownCollections = _collections.map((c) => c.id).toSet();
    final addedCollections = <Collection>[];
    for (final collection in incoming.collections) {
      if (knownCollections.contains(collection.id)) continue;
      knownCollections.add(collection.id);
      addedCollections.add(collection);
    }

    final existing = _notes.map((n) => n.id).toSet();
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

    if (addedCollections.isNotEmpty) {
      _collections = <Collection>[..._collections, ...addedCollections];
    }
    if (addedNotes.isNotEmpty) {
      _notes = <Note>[...addedNotes, ..._notes];
    }
    _scheduleSave(immediately: true);
    notifyListeners();
    return addedNotes.length;
  }

  /// The recordings index as it is on disk, so a backup can pack it with the
  /// notes.
  RecordingsIndex get recordingsIndex =>
      RecordingsIndex(recordings: _recordings);

  /// Adds the clips a restore brought back. A clip is kept only when its note
  /// is here, and a clip already in the index (or a file already listed) is
  /// skipped, so restoring the same file twice does not double the rows.
  Future<int> importRecordings(Iterable<Recording> incoming) async {
    final knownIds = _recordings.map((r) => r.id).toSet();
    final knownFiles = _recordings.map((r) => r.fileName).toSet();
    final noteIds = _notes.map((n) => n.id).toSet();
    final added = <Recording>[];
    for (final recording in incoming) {
      if (!noteIds.contains(recording.noteId)) continue;
      if (!knownIds.add(recording.id)) continue;
      if (!knownFiles.add(recording.fileName)) continue;
      added.add(recording);
    }
    if (added.isEmpty) return 0;
    _recordings = <Recording>[..._recordings, ...added];
    notifyListeners();
    await recordingsRepository.save(RecordingsIndex(recordings: _recordings));
    return added.length;
  }

  void setLocale(String localeId) {
    if (_settings.localeId == localeId) return;
    _settings = _settings.copyWith(localeId: localeId);
    _scheduleSave(immediately: true);
    notifyListeners();
  }

  /// The interface language, or null to follow the phone.
  Locale? get uiLocale => switch (_settings.uiLanguageName) {
        'ar' => const Locale('ar'),
        'en' => const Locale('en'),
        _ => null,
      };

  void setUiLanguage(String name) {
    if (_settings.uiLanguageName == name) return;
    _settings = _settings.copyWith(uiLanguageName: name);
    _scheduleSave(immediately: true);
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    final name = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    if (_settings.themeModeName == name) return;
    _settings = _settings.copyWith(themeModeName: name);
    _scheduleSave(immediately: true);
    notifyListeners();
  }

  ThemeMode get themeMode => switch (_settings.themeModeName) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  NotesDocument get document => NotesDocument(
        notes: _notes,
        collections: _collections,
        settings: _settings,
      );

  /// Writes immediately; used before the app goes to the background and by
  /// the backup flow.
  Future<void> flush() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    await _persist();
    await recordingsRepository.save(RecordingsIndex(recordings: _recordings));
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
      _saveError = null;
      _lastSavedAt = DateTime.now();
    } catch (error) {
      _saveError = 'Could not save: $error';
    }
    // A save can finish after the page is gone; nothing is listening then.
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
    // Best effort: the last edits should not be lost when the page closes.
    unawaited(store.save(document));
    super.dispose();
  }
}
