import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';
import 'package:voicenotesflutter/features/backup/data/models/backup_decode.dart';

Note note(String id, String title, {String? collectionId, String body = ''}) =>
    Note(
      id: id,
      title: title,
      body: body,
      collectionId: collectionId,
      created: DateTime(2026, 12, 1, 10),
      updated: DateTime(2026, 12, 6, 18, 20),
    );

void main() {
  group('stored file', () {
    test('a version 1 file loads with no collections and every note', () {
      const raw = '''
      {
        "version": 1,
        "notes": [
          {"id": "n1", "title": "Shopping", "body": "milk", "pin": 1,
           "created": 1700000000000, "updated": 1700000000000},
          {"id": "n2", "title": "Ideas", "body": "", "pin": 0,
           "created": 1700000000000, "updated": 1700000000000}
        ],
        "settings": {"localeId": "ar-EG", "themeMode": "dark"}
      }
      ''';
      final document = NotesDocument.decode(raw);
      expect(document.collections, isEmpty);
      expect(document.notes.map((n) => n.id), <String>['n1', 'n2']);
      expect(document.notes.every((n) => n.collectionId == null), isTrue);
      expect(document.notes.first.pinned, isTrue);
      expect(document.settings.themeModeName, 'dark');
    });

    test('a file with no version at all still loads', () {
      const raw = '{"notes": [{"id": "n1", "title": "Old", "body": "text"}]}';
      final document = NotesDocument.decode(raw);
      expect(document.notes.single.title, 'Old');
      expect(document.collections, isEmpty);
    });

    test('version 2 round trip keeps collections and the assignment', () {
      final collection = Collection(
        id: 'c1',
        name: 'Work',
        created: DateTime(2026, 12, 1),
      );
      final document = NotesDocument(
        notes: <Note>[note('n1', 'Plan', collectionId: 'c1')],
        collections: <Collection>[collection],
      );
      final again = NotesDocument.decode(jsonEncode(document.toJson()));
      expect(again.collections.single, collection);
      expect(again.notes.single.collectionId, 'c1');
      expect(again.toJson()['version'], NotesDocument.currentVersion);
    });

    test(
      'a note pointing at a collection missing from the file keeps the note',
      () {
        const raw = '''
      {"version": 2, "notes": [{"id": "n1", "title": "Kept", "collectionId": "gone"}],
       "collections": []}
      ''';
        final document = NotesDocument.decode(raw);
        expect(document.notes.single.title, 'Kept');
        expect(document.notes.single.collectionId, isNull);
      },
    );

    test('a note with no collection writes no collectionId field', () {
      expect(note('n1', 'Loose').toJson().containsKey('collectionId'), isFalse);
    });
  });

  group('backups', () {
    test('an old plain-array backup still restores every note', () {
      const raw = '''
      [{"id": "n1", "title": "From the web", "body": "one", "pin": 0,
        "created": 1700000000000, "updated": 1700000000000}]
      ''';
      final document = decodeBackup(raw);
      expect(document.notes.single.title, 'From the web');
      expect(document.collections, isEmpty);
    });

    test('an old object backup still restores every note', () {
      const raw = '{"notes": [{"id": "n1", "title": "Object shape"}]}';
      expect(decodeBackup(raw).notes.single.title, 'Object shape');
    });

    test('a new backup restores notes, collections and settings', () {
      final document = NotesDocument(
        notes: <Note>[note('n1', 'Plan', collectionId: 'c1')],
        collections: <Collection>[
          Collection(id: 'c1', name: 'Work', created: DateTime(2026, 12, 1)),
        ],
        settings: const AppSettings(localeId: 'en-US', themeModeName: 'light'),
      );
      final restored = decodeBackup(jsonEncode(document.toJson()));
      expect(restored.collections.single.name, 'Work');
      expect(restored.notes.single.collectionId, 'c1');
      expect(restored.settings.localeId, 'en-US');
    });

    test('a new backup is still readable by the older build', () {
      final document = NotesDocument(
        notes: <Note>[note('n1', 'Plan', collectionId: 'c1')],
        collections: <Collection>[
          Collection(id: 'c1', name: 'Work', created: DateTime(2026, 12, 1)),
        ],
      );
      // The version 1 restore path: jsonDecode, take `notes`, read the notes.
      final decoded = jsonDecode(jsonEncode(document.toJson()));
      expect(decoded, isA<Map<String, dynamic>>());
      final notes = (decoded as Map<String, dynamic>)['notes'];
      expect(notes, isA<List<Object?>>());
      final first = Note.fromJson(
        (notes as List<Object?>).first as Map<String, dynamic>,
      );
      expect(first.id, 'n1');
      expect(first.title, 'Plan');
    });

    test('unrelated json is refused', () {
      expect(() => decodeBackup('{"hello": 1}'), throwsFormatException);
      expect(() => decodeBackup('not json'), throwsFormatException);
    });
  });

  group('controller', () {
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

    test('creates a collection and persists it', () async {
      final collection = controller.createCollection('  Work  ');
      expect(collection.name, 'Work');
      expect(controller.collections.single.id, collection.id);
      await controller.flush();
      expect(store.document.collections.single.name, 'Work');
    });

    test('an empty name still makes a usable collection', () {
      expect(controller.createCollection('   ').name, 'Untitled');
    });

    test('renames a collection', () async {
      final collection = controller.createCollection('Work');
      controller.renameCollection(collection.id, 'Job');
      expect(controller.collections.single.name, 'Job');
      controller.renameCollection(collection.id, '   ');
      expect(controller.collections.single.name, 'Job');
    });

    test('deleting a collection moves its notes to No collection, never deletes them', () async {
      final work = controller.createCollection('Work');
      final a = controller.createNote();
      controller.moveNoteToCollection(a.id, work.id);
      final b = controller.createNote();

      controller.deleteCollection(work.id);

      expect(controller.collections, isEmpty);
      expect(controller.notes.length, 2);
      expect(controller.notes.every((n) => n.collectionId == null), isTrue);
      expect(controller.unfiledCount, 2);
      expect(
        controller.notes.map((n) => n.id),
        containsAll(<String>[a.id, b.id]),
      );
      await controller.flush();
      expect(store.document.notes.length, 2);
    });

    test('deleting the open collection falls back to All notes', () {
      final work = controller.createCollection('Work');
      controller.openView(CollectionView.collection(work.id));
      controller.deleteCollection(work.id);
      expect(controller.view.isAll, isTrue);
    });

    test('moves a note between collections and back out', () {
      final work = controller.createCollection('Work');
      final home = controller.createCollection('Home');
      final a = controller.createNote();

      controller.moveNoteToCollection(a.id, work.id);
      expect(controller.selectedNote?.collectionId, work.id);

      controller.moveNoteToCollection(a.id, home.id);
      expect(controller.selectedNote?.collectionId, home.id);

      controller.moveNoteToCollection(a.id, null);
      expect(controller.selectedNote?.collectionId, isNull);
    });

    test('moving to a collection that does not exist does nothing', () {
      final a = controller.createNote();
      controller.moveNoteToCollection(a.id, 'nope');
      expect(controller.selectedNote?.collectionId, isNull);
    });

    test('a new note is created inside the open collection', () {
      final work = controller.createCollection('Work');
      controller.openView(CollectionView.collection(work.id));
      final inside = controller.createNote();
      expect(inside.collectionId, work.id);

      controller.openView(const CollectionView.all());
      final loose = controller.createNote();
      expect(loose.collectionId, isNull);
    });

    test('the list and the counts follow the open collection', () {
      final work = controller.createCollection('Work');
      final a = controller.createNote();
      final b = controller.createNote();
      controller.moveNoteToCollection(a.id, work.id);

      controller.openView(CollectionView.collection(work.id));
      expect(controller.visibleNotes.map((n) => n.id), <String>[a.id]);
      expect(controller.countFor(const CollectionView.all()), 2);
      expect(controller.unfiledCount, 1);

      controller.openView(const CollectionView.unfiled());
      expect(controller.visibleNotes.map((n) => n.id), <String>[b.id]);

      controller.openView(const CollectionView.all());
      expect(controller.visibleNotes.length, 2);
    });

    test('search stays inside the open collection', () {
      final work = controller.createCollection('Work');
      final a = controller.createNote();
      final b = controller.createNote();
      controller.editNote(a.id, title: 'Plan', body: 'invoice for the client');
      controller.editNote(b.id, title: 'Plan', body: 'invoice at home');
      controller.moveNoteToCollection(a.id, work.id);

      controller.setQuery('invoice');
      controller.openView(CollectionView.collection(work.id));
      expect(controller.visibleNotes.map((n) => n.id), <String>[a.id]);

      controller.openView(const CollectionView.all());
      expect(controller.visibleNotes.length, 2);
    });

    test('opening another collection drops a selection that is not in it', () {
      final work = controller.createCollection('Work');
      final loose = controller.createNote();
      expect(controller.selectedNote?.id, loose.id);

      // The open note is not in Work, so nothing stays open.
      controller.openView(CollectionView.collection(work.id));
      expect(controller.selectedNote, isNull);

      controller.openView(const CollectionView.unfiled());
      controller.select(loose.id);
      expect(controller.selectedNote?.id, loose.id);

      controller.openView(CollectionView.collection(work.id));
      expect(controller.selectedNote, isNull);
    });

    test('collections survive a reload', () async {
      final work = controller.createCollection('Work');
      final a = controller.createNote();
      controller.moveNoteToCollection(a.id, work.id);
      await controller.flush();

      final reopened = NotesCubit(
        store: store,
        recordingsRepository: MemoryRecordingsRepository(),
      );
      await reopened.load();
      expect(reopened.collections.single.name, 'Work');
      expect(reopened.notes.single.collectionId, work.id);
      reopened.close();
    });

    test('a restored backup brings its collections with it', () async {
      final work = controller.createCollection('Work');
      await controller.flush();
      final backup = controller.document;

      final fresh = NotesCubit(
        store: MemoryNotesRepository(),
        recordingsRepository: MemoryRecordingsRepository(),
      );
      await fresh.load();
      final added = fresh.importDocument(backup);
      expect(added, 0);
      expect(fresh.collections.single.id, work.id);
      await fresh.flush();
      fresh.close();
    });

    test(
      'import merges collections by id instead of duplicating them',
      () async {
        final work = controller.createCollection('Work');
        final a = controller.createNote();
        controller.moveNoteToCollection(a.id, work.id);

        final added = controller.importDocument(
          NotesDocument(
            notes: <Note>[
              note('n9', 'From backup', collectionId: work.id),
              note('n8', 'Orphan', collectionId: 'missing'),
            ],
            collections: <Collection>[
              Collection(
                id: work.id,
                name: 'Work',
                created: DateTime(2026, 12, 1),
              ),
              Collection(
                id: 'c2',
                name: 'Travel',
                created: DateTime(2026, 12, 2),
              ),
            ],
          ),
        );

        expect(added, 2);
        expect(controller.collections.map((c) => c.name), <String>[
          'Work',
          'Travel',
        ]);
        expect(controller.notes.length, 3);
        expect(
          controller.notes.firstWhere((n) => n.id == 'n9').collectionId,
          work.id,
        );
        // A collection the backup never carried cannot be referenced: the note
        // is kept and simply has no collection.
        expect(
          controller.notes.firstWhere((n) => n.id == 'n8').collectionId,
          isNull,
        );
      },
    );
  });
}
