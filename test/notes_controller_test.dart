import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';

void main() {
  late MemoryNotesRepository store;
  late NotesCubit controller;

  setUp(() async {
    store = MemoryNotesRepository();
    controller = NotesCubit(
      store: store,
      recordingsRepository: MemoryRecordingsRepository(),
    );
    await controller.load();
  });

  tearDown(() => controller.close());

  test('starts empty', () {
    expect(controller.notes, isEmpty);
    expect(controller.selectedNote, isNull);
  });

  test('creates a note, selects it and persists it', () async {
    final note = controller.createNote();
    expect(controller.selectedNote?.id, note.id);
    await controller.flush();
    expect(store.document.notes.single.id, note.id);
  });

  test('edits update the text', () async {
    final note = controller.createNote();
    controller.editNote(note.id, title: 'Title', body: 'Body');
    final edited = controller.selectedNote!;
    expect(edited.title, 'Title');
    expect(edited.body, 'Body');
  });

  test('search ignores arabic diacritics and alef variants', () {
    final note = controller.createNote();
    controller.editNote(note.id, body: 'مُحَمَّد اتصل بيه بكرة');
    controller.setQuery('احمد');
    expect(controller.visibleNotes, isEmpty);
    controller.setQuery('محمد');
    expect(controller.visibleNotes.single.id, note.id);
    controller.setQuery('اتصل');
    expect(controller.visibleNotes.single.id, note.id);
  });

  test('pinned notes sort first, then most recently edited', () async {
    final older = controller.createNote();
    controller.editNote(older.id, body: 'older');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final newer = controller.createNote();
    controller.editNote(newer.id, body: 'newer');

    expect(controller.visibleNotes.first.id, newer.id);

    controller.togglePin(older.id);
    expect(controller.visibleNotes.first.id, older.id);
    expect(controller.visibleNotes.first.pinned, isTrue);
    expect(controller.visibleNotes.last.id, newer.id);

    controller.togglePin(older.id);
    expect(controller.visibleNotes.every((note) => !note.pinned), isTrue);
  });

  test('delete removes the note and clears the selection', () async {
    final note = controller.createNote();
    controller.deleteNote(note.id);
    expect(controller.notes, isEmpty);
    expect(controller.selectedNote, isNull);
  });

  test('import skips notes that already exist', () {
    final note = controller.createNote();
    controller.editNote(note.id, body: 'keep me');
    final incoming = <Note>[
      controller.notes.single,
      Note(
        id: 'new',
        body: 'fresh',
        created: DateTime(2026),
        updated: DateTime(2026),
      ),
    ];
    final added = controller.importNotes(incoming);
    expect(added, 1);
    expect(controller.notes.length, 2);
    expect(controller.notes.first.id, 'new');
  });

  test('settings survive a reload', () async {
    controller.setLocale('en-GB');
    controller.setThemeMode(ThemeMode.dark);
    await controller.flush();

    final reloaded = NotesCubit(
      store: store,
      recordingsRepository: MemoryRecordingsRepository(),
    );
    await reloaded.load();
    expect(reloaded.settings.localeId, 'en-GB');
    expect(reloaded.themeMode, ThemeMode.dark);
    reloaded.close();
  });

  test('notes survive a reload', () async {
    final note = controller.createNote();
    controller.editNote(note.id, title: 'Persisted', body: 'still here');
    await controller.flush();

    final reloaded = NotesCubit(
      store: store,
      recordingsRepository: MemoryRecordingsRepository(),
    );
    await reloaded.load();
    expect(reloaded.notes.single.title, 'Persisted');
    expect(reloaded.notes.single.body, 'still here');
    reloaded.close();
  });
}
