import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/features/notes/data/datasources/notes_document_store.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';

/// The repository against an in-memory store: what it does with a file it
/// cannot read is the part worth pinning, because the alternative is losing
/// his notes.
void main() {
  final stamp = DateTime(2026, 12, 12, 9);

  test('an empty store loads an empty document', () async {
    final repository = FileNotesRepository(store: MemoryNotesDocumentStore());
    final document = await repository.load();
    expect(document.notes, isEmpty);
    expect(document.collections, isEmpty);
  });

  test('what it saves is what it loads back', () async {
    final store = MemoryNotesDocumentStore();
    final repository = FileNotesRepository(store: store);
    final document = NotesDocument(
      notes: <Note>[
        Note(
          id: 'a',
          title: 'اجتماع',
          body: 'بكرة الصبح',
          created: stamp,
          updated: stamp,
        ),
      ],
    );

    await repository.save(document);
    expect(store.writes, 1);

    final loaded = await repository.load();
    expect(loaded.notes.single.title, 'اجتماع');
    expect(loaded.notes.single.body, 'بكرة الصبح');
  });

  test('an unreadable file is kept, and the app starts clean', () async {
    final store = MemoryNotesDocumentStore('not json at all');
    final repository = FileNotesRepository(store: store);

    final document = await repository.load();

    expect(document.notes, isEmpty, reason: 'it must not throw on the way up');
    expect(store.raw, 'not json at all', reason: 'the file is not overwritten');
  });

  test('the saved text is the document the app reads', () async {
    final store = MemoryNotesDocumentStore();
    final repository = FileNotesRepository(store: store);
    await repository.save(
      NotesDocument(
        notes: <Note>[
          Note(id: 'a', title: 'x', created: stamp, updated: stamp),
        ],
      ),
    );
    final decoded = jsonDecode(store.raw!) as Map<String, dynamic>;
    expect(decoded['version'], NotesDocument.currentVersion);
    expect((decoded['notes'] as List).length, 1);
  });
}
