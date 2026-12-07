import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/notes_store.dart';
import '../models/note.dart';
import '../models/notes_document.dart';
import '../utils/text_utils.dart';

/// Holds the note list, the search query, the selection and the preferences,
/// and writes the document back to the store with a short debounce.
class NotesController extends ChangeNotifier {
  NotesController({required this.store});

  final NotesStore store;

  static const Duration _saveDebounce = Duration(milliseconds: 450);

  List<Note> _notes = const <Note>[];
  String _query = '';
  String? _selectedId;
  AppSettings _settings = const AppSettings();
  DateTime? _lastSavedAt;
  String? _saveError;
  bool _ready = false;
  Timer? _saveTimer;

  bool get isReady => _ready;
  String get query => _query;
  AppSettings get settings => _settings;
  DateTime? get lastSavedAt => _lastSavedAt;
  String? get saveError => _saveError;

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

  /// Pinned first, then most recently edited. Filtered by the search query,
  /// which ignores Arabic diacritics and alef/ya/ta-marbuta variants.
  List<Note> get visibleNotes {
    final needle = normalizeForSearch(_query);
    final matched = needle.isEmpty
        ? List<Note>.of(_notes)
        : _notes
            .where((n) => normalizeForSearch('${n.title} ${n.body}').contains(needle))
            .toList();
    matched.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updated.compareTo(a.updated);
    });
    return matched;
  }

  Future<void> load() async {
    final document = await store.load();
    _notes = List<Note>.of(document.notes);
    _settings = document.settings;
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

  Note createNote() {
    final now = DateTime.now();
    final note = Note(id: newNoteId(), created: now, updated: now);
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
    _scheduleSave(immediately: true);
    notifyListeners();
  }

  /// Merges notes from a backup file. Notes whose id is already present are
  /// skipped, matching how the web version restores. Returns how many landed.
  int importNotes(Iterable<Note> incoming) {
    final existing = _notes.map((n) => n.id).toSet();
    final added = <Note>[];
    for (final note in incoming) {
      if (existing.contains(note.id)) continue;
      existing.add(note.id);
      added.add(note);
    }
    if (added.isEmpty) return 0;
    _notes = <Note>[...added, ..._notes];
    _scheduleSave(immediately: true);
    notifyListeners();
    return added.length;
  }

  void setLocale(String localeId) {
    if (_settings.localeId == localeId) return;
    _settings = _settings.copyWith(localeId: localeId);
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

  NotesDocument get document => NotesDocument(notes: _notes, settings: _settings);

  /// Writes immediately; used before the app goes to the background and by
  /// the backup flow.
  Future<void> flush() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    await _persist();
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
    notifyListeners();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    // Best effort: the last edits should not be lost when the page closes.
    unawaited(store.save(document));
    super.dispose();
  }
}
