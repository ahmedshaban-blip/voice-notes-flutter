import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/features/notes/domain/repositories/notes_repository.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';

/// The controller is what every screen talks to. These pin the rules it has
/// always had: what the list shows, what a collection does, and what happens
/// to the audio when a note goes.
void main() {
  Note note(
    String id, {
    String title = '',
    String body = '',
    bool pinned = false,
    String? collectionId,
    int hour = 0,
  }) {
    final stamp = DateTime(2026, 12, 1, hour);
    return Note(
      id: id,
      title: title,
      body: body,
      pinned: pinned,
      collectionId: collectionId,
      created: stamp,
      updated: stamp,
    );
  }

  NotesCubit build({
    NotesDocument document = const NotesDocument(),
    RecordingsIndex index = const RecordingsIndex(),
    NotesRepository? store,
    MemoryRecordingsRepository? recordings,
  }) => NotesCubit(
    store: store ?? MemoryNotesRepository(document),
    recordingsRepository: recordings ?? MemoryRecordingsRepository(index),
  );

  group('what the list shows', () {
    test('pinned notes first, then the most recently edited', () async {
      final controller = build(
        document: NotesDocument(
          notes: <Note>[
            note('a', title: 'a', hour: 8),
            note('b', title: 'b', pinned: true, hour: 9),
            note('c', title: 'c', hour: 12),
          ],
        ),
      );
      await controller.load();
      expect(controller.visibleNotes.map((Note n) => n.id).toList(), <String>[
        'b',
        'c',
        'a',
      ]);
      controller.close();
    });

    test('the search folds the Arabic letter variants', () async {
      final controller = build(
        document: NotesDocument(
          notes: <Note>[
            note('a', title: 'أحمد في الشغل'),
            note('b', title: 'قهوة'),
          ],
        ),
      );
      await controller.load();
      controller.setQuery('احمد');
      expect(controller.visibleNotes.map((Note n) => n.id), <String>['a']);
      controller.setQuery('غير موجود');
      expect(controller.visibleNotes, isEmpty);
      controller.close();
    });

    test('a collection view shows only its own notes', () async {
      final controller = build(
        document: NotesDocument(
          notes: <Note>[
            note('a', collectionId: 'c1'),
            note('b'),
            note('c', collectionId: 'c2'),
          ],
          collections: <Collection>[
            Collection(id: 'c1', name: 'الشغل', created: DateTime(2026)),
            Collection(id: 'c2', name: 'بيت', created: DateTime(2026)),
          ],
        ),
      );
      await controller.load();
      controller.openView(const CollectionView.collection('c1'));
      expect(controller.visibleNotes.map((Note n) => n.id), <String>['a']);
      expect(controller.openCollection?.name, 'الشغل');
      controller.openView(const CollectionView.unfiled());
      expect(controller.visibleNotes.map((Note n) => n.id), <String>['b']);
      expect(controller.countFor(const CollectionView.all()), 3);
      expect(controller.unfiledCount, 1);
      expect(controller.collectionName('c2'), 'بيت');
      expect(controller.collectionName(null), 'No collection');
      controller.close();
    });

    test('opening another view lets go of a note that is not in it', () async {
      final controller = build(
        document: NotesDocument(
          notes: <Note>[
            note('a', collectionId: 'c1'),
            note('b'),
          ],
          collections: <Collection>[
            Collection(id: 'c1', name: 'x', created: DateTime(2026)),
          ],
        ),
      );
      await controller.load();
      controller.select('b');
      controller.openView(const CollectionView.collection('c1'));
      expect(controller.selectedNote, isNull);
      controller.select('a');
      controller.openView(const CollectionView.all());
      expect(controller.selectedNote?.id, 'a');
      controller.close();
    });
  });

  group('notes', () {
    test('a new note lands in the open collection', () async {
      final controller = build(
        document: NotesDocument(
          collections: <Collection>[
            Collection(id: 'c1', name: 'x', created: DateTime(2026)),
          ],
        ),
      );
      await controller.load();
      controller.openView(const CollectionView.collection('c1'));
      final created = controller.createNote();
      expect(created.collectionId, 'c1');
      expect(controller.selectedNote?.id, created.id);

      controller.openView(const CollectionView.all());
      expect(controller.createNote().collectionId, isNull);
      controller.close();
    });

    test('editing writes the fields and bumps the stamp', () async {
      final controller = build(
        document: NotesDocument(notes: <Note>[note('a', hour: 8)]),
      );
      await controller.load();
      final before = controller.notes.single.updated;
      controller.editNote('a', title: 't', body: 'b');
      expect(controller.notes.single.title, 't');
      expect(controller.notes.single.body, 'b');
      expect(controller.notes.single.updated.isAfter(before), isTrue);
      // The same values again are not an edit.
      final after = controller.notes.single.updated;
      controller.editNote('a', title: 't', body: 'b');
      expect(controller.notes.single.updated, after);
      controller.close();
    });

    test('pinning flips the flag', () async {
      final controller = build(
        document: NotesDocument(notes: <Note>[note('a')]),
      );
      await controller.load();
      controller.togglePin('a');
      expect(controller.notes.single.pinned, isTrue);
      controller.togglePin('a');
      expect(controller.notes.single.pinned, isFalse);
      controller.close();
    });

    test('moving a note needs a collection that exists', () async {
      final controller = build(
        document: NotesDocument(
          notes: <Note>[note('a')],
          collections: <Collection>[
            Collection(id: 'c1', name: 'x', created: DateTime(2026)),
          ],
        ),
      );
      await controller.load();
      controller.moveNoteToCollection('a', 'c1');
      expect(controller.notes.single.collectionId, 'c1');
      controller.moveNoteToCollection('a', 'nope');
      expect(controller.notes.single.collectionId, 'c1');
      controller.moveNoteToCollection('a', null);
      expect(controller.notes.single.collectionId, isNull);
      controller.close();
    });
  });

  group('collections', () {
    test('creating, renaming and deleting one', () async {
      final controller = build();
      await controller.load();
      final created = controller.createCollection('  الشغل  ');
      expect(created.name, 'الشغل');
      expect(controller.collections.length, 1);
      controller.renameCollection(created.id, 'بيت');
      expect(controller.collections.single.name, 'بيت');
      controller.renameCollection(created.id, '   ');
      expect(controller.collections.single.name, 'بيت');
      controller.close();
    });

    test('deleting a collection never deletes a note', () async {
      final controller = build(
        document: NotesDocument(
          notes: <Note>[note('a', collectionId: 'c1')],
          collections: <Collection>[
            Collection(id: 'c1', name: 'x', created: DateTime(2026)),
          ],
        ),
      );
      await controller.load();
      controller.openView(const CollectionView.collection('c1'));
      controller.deleteCollection('c1');
      expect(controller.notes.single.id, 'a');
      expect(controller.notes.single.collectionId, isNull);
      expect(controller.collections, isEmpty);
      expect(controller.view.isAll, isTrue);
      controller.close();
    });
  });

  group('importing a backup', () {
    test('merges new notes and collections and skips what is already here', () async {
      final controller = build(
        document: NotesDocument(
          notes: <Note>[note('a')],
          collections: <Collection>[
            Collection(id: 'c1', name: 'x', created: DateTime(2026)),
          ],
        ),
      );
      await controller.load();
      final added = controller.importDocument(
        NotesDocument(
          notes: <Note>[
            note('a'),
            note('b', collectionId: 'c1'),
            note('c', collectionId: 'gone'),
          ],
          collections: <Collection>[
            Collection(id: 'c1', name: 'x', created: DateTime(2026)),
            Collection(id: 'c9', name: 'new', created: DateTime(2026)),
          ],
        ),
      );
      expect(added, 2);
      expect(controller.notes.length, 3);
      expect(controller.collections.length, 2);
      expect(controller.collectionById('c9')?.name, 'new');
      // A note pointing at a collection the file did not bring loses the link.
      expect(controller.collectionById(null), isNull);
      expect(
        controller.notes.firstWhere((Note n) => n.id == 'c').collectionId,
        isNull,
      );
      controller.close();
    });

    test('importNotes is importDocument with notes only', () async {
      final controller = build();
      await controller.load();
      expect(controller.importNotes(<Note>[note('a'), note('b')]), 2);
      expect(controller.importNotes(<Note>[note('a')]), 0);
      controller.close();
    });

    test('a clip is kept only when its note is here', () async {
      final controller = build(
        document: NotesDocument(notes: <Note>[note('a')]),
      );
      await controller.load();
      final added = await controller.importRecordings(<Recording>[
        Recording(
          id: 'r1',
          noteId: 'a',
          fileName: '1.m4a',
          durationMs: 1,
          created: DateTime(2026),
        ),
        Recording(
          id: 'r2',
          noteId: 'gone',
          fileName: '2.m4a',
          durationMs: 1,
          created: DateTime(2026),
        ),
        Recording(
          id: 'r1',
          noteId: 'a',
          fileName: '3.m4a',
          durationMs: 1,
          created: DateTime(2026),
        ),
      ]);
      expect(added, 1);
      expect(controller.recordings.single.id, 'r1');
      controller.close();
    });
  });

  group('recordings', () {
    test(
      'loading drops the clips whose note is gone and deletes their files',
      () async {
        final recordings = MemoryRecordingsRepository(
          RecordingsIndex(
            recordings: <Recording>[
              Recording(
                id: 'r1',
                noteId: 'a',
                fileName: '1.m4a',
                durationMs: 1,
                created: DateTime(2026),
              ),
              Recording(
                id: 'r2',
                noteId: 'gone',
                fileName: '2.m4a',
                durationMs: 1,
                created: DateTime(2026),
              ),
            ],
          ),
        );
        recordings.files.addAll(<String>['1.m4a', '2.m4a']);
        final controller = build(
          document: NotesDocument(notes: <Note>[note('a')]),
          recordings: recordings,
        );
        await controller.load();
        expect(controller.recordings.map((Recording r) => r.id), <String>[
          'r1',
        ]);
        expect(recordings.files, <String>['1.m4a']);
        controller.close();
      },
    );

    test('a note keeps its clips newest first', () async {
      final controller = build(
        document: NotesDocument(notes: <Note>[note('a')]),
        index: RecordingsIndex(
          recordings: <Recording>[
            Recording(
              id: 'old',
              noteId: 'a',
              fileName: '1.m4a',
              durationMs: 1,
              created: DateTime(2026, 1, 1),
            ),
            Recording(
              id: 'new',
              noteId: 'a',
              fileName: '2.m4a',
              durationMs: 1,
              created: DateTime(2026, 2, 1),
            ),
          ],
        ),
      );
      await controller.load();
      expect(controller.recordingsFor('a').map((Recording r) => r.id), <String>[
        'new',
        'old',
      ]);
      expect(controller.latestRecordingFor('a')?.id, 'new');
      expect(controller.latestRecordingFor('other'), isNull);
      controller.close();
    });

    test('deleting a note takes its audio with it', () async {
      final recordings = MemoryRecordingsRepository(
        RecordingsIndex(
          recordings: <Recording>[
            Recording(
              id: 'r1',
              noteId: 'a',
              fileName: '1.m4a',
              durationMs: 1,
              created: DateTime(2026),
            ),
          ],
        ),
      );
      recordings.files.add('1.m4a');
      final controller = build(
        document: NotesDocument(notes: <Note>[note('a')]),
        recordings: recordings,
      );
      await controller.load();
      controller.select('a');
      controller.deleteNote('a');
      expect(controller.notes, isEmpty);
      expect(controller.selectedNote, isNull);
      expect(controller.recordings, isEmpty);
      await Future<void>.delayed(Duration.zero);
      expect(recordings.files, isEmpty);
      controller.close();
    });

    test('adding a clip writes the index straight away', () async {
      final recordings = MemoryRecordingsRepository();
      final controller = build(
        document: NotesDocument(notes: <Note>[note('a')]),
        recordings: recordings,
      );
      await controller.load();
      final before = recordings.saveCount;
      await controller.addRecording(
        Recording(
          id: 'r1',
          noteId: 'a',
          fileName: '1.m4a',
          durationMs: 1,
          created: DateTime(2026),
        ),
      );
      expect(recordings.saveCount, before + 1);
      await controller.removeRecording('r1');
      expect(controller.recordings, isEmpty);
      controller.close();
    });
  });

  group('settings', () {
    test('theme and language round trip through the stored names', () async {
      final store = MemoryNotesRepository();
      final controller = build(store: store);
      await controller.load();
      controller.setThemeMode(ThemeMode.dark);
      expect(controller.themeMode, ThemeMode.dark);
      controller.setThemeMode(ThemeMode.light);
      expect(controller.themeMode, ThemeMode.light);
      controller.setThemeMode(ThemeMode.system);
      expect(controller.themeMode, ThemeMode.system);

      controller.setUiLanguage('ar');
      expect(controller.uiLocale?.languageCode, 'ar');
      controller.setUiLanguage('en');
      expect(controller.uiLocale?.languageCode, 'en');
      controller.setUiLanguage('system');
      expect(controller.uiLocale, isNull);

      controller.setLocale('en-US');
      expect(controller.settings.localeId, 'en-US');
      await Future<void>.delayed(Duration.zero);
      expect(store.saveCount, greaterThan(0));
      expect(store.document.settings.themeModeName, 'system');
      expect(store.document.settings.uiLanguageName, 'system');
      controller.close();
    });
  });

  group('saving', () {
    test('flush writes the document and the index', () async {
      final store = MemoryNotesRepository();
      final recordings = MemoryRecordingsRepository();
      final controller = build(store: store, recordings: recordings);
      await controller.load();
      controller.editNote('missing', title: 'x');
      await controller.flush();
      expect(store.saveCount, 1);
      expect(recordings.saveCount, 1);
      controller.close();
    });

    test('a store that refuses says so instead of throwing', () async {
      final store = _RefusingStore();
      final controller = build(store: store);
      await controller.load();
      controller.createCollection('x');
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(controller.saveError, isNotNull);
      controller.close();
    });
  });

  test(
    'a view pointing at a collection that is gone falls back to all',
    () async {
      final controller = build(
        document: NotesDocument(notes: <Note>[note('a', collectionId: 'c1')]),
      );
      await controller.load();
      expect(controller.view.isAll, isTrue);
      expect(controller.isReady, isTrue);
      controller.close();
    },
  );
}

/// A store that writes once and then refuses, the way a full disk would.
class _RefusingStore implements NotesRepository {
  var _writes = 0;

  @override
  Future<NotesDocument> load() async => const NotesDocument();

  @override
  Future<void> save(NotesDocument document) async {
    _writes++;
    // The first write fails, the last one from dispose() is allowed through.
    if (_writes == 1) throw StateError('no room');
  }
}
