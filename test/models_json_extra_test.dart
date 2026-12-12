import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';

/// The file on the phone is the one thing this app cannot lose. Every shape it
/// has ever written, and every shape it has to survive, is pinned here.
void main() {
  final created = DateTime(2026, 12, 1, 8, 30);

  group('Collection', () {
    test('json round trip keeps every field', () {
      final collection = Collection(id: 'c1', name: 'الشغل', created: _dec1);
      expect(Collection.fromJson(collection.toJson()), collection);
    });

    test('a missing id is replaced with a new one', () {
      final collection = Collection.fromJson(<String, dynamic>{'name': 'x'});
      expect(collection.id.startsWith('c'), isTrue);
      expect(collection.id.length, greaterThan(1));
    });

    test('a blank name reads back as Untitled', () {
      expect(
        Collection.fromJson(<String, dynamic>{'id': 'c2', 'name': '   '}).name,
        'Untitled',
      );
    });

    test('copyWith renames and keeps the rest', () {
      final collection = Collection(id: 'c1', name: 'a', created: _dec1);
      expect(collection.copyWith(name: 'b').name, 'b');
      expect(collection.copyWith().id, 'c1');
    });
  });

  group('Recording', () {
    test('json round trip keeps the source', () {
      final recording = Recording(
        id: 'r1',
        noteId: 'n1',
        fileName: 'a.m4a',
        durationMs: 4200,
        created: created,
        source: RecordingSource.standalone,
      );
      final back = Recording.fromJson(recording.toJson());
      expect(back, recording);
      expect(back.isStandalone, isTrue);
      expect(back.label, 'Voice clip');
    });

    test('a file with no source reads back as dictation audio', () {
      final back = Recording.fromJson(<String, dynamic>{
        'id': 'r2',
        'noteId': 'n1',
        'file': 'b.m4a',
        'ms': 1000,
        'created': created.millisecondsSinceEpoch,
      });
      expect(back.source, RecordingSource.dictation);
      expect(back.label, 'Dictation audio');
    });

    test('a recording with no id gets one', () {
      final back = Recording.fromJson(<String, dynamic>{'file': 'c.m4a'});
      expect(back.id.startsWith('r'), isTrue);
    });
  });

  group('RecordingsIndex', () {
    test('round trips through encode and decode', () {
      final index = RecordingsIndex(
        recordings: <Recording>[
          Recording(
            id: 'r1',
            noteId: 'n1',
            fileName: 'a.m4a',
            durationMs: 10,
            created: created,
          ),
        ],
      );
      expect(
        RecordingsIndex.decode(index.encode()).recordings,
        index.recordings,
      );
    });

    test('skips a row with no file and a repeated id', () {
      final index = RecordingsIndex.fromJson(<String, dynamic>{
        'recordings': <Object?>[
          <String, dynamic>{'id': 'r1', 'noteId': 'n1', 'file': 'a.m4a'},
          <String, dynamic>{'id': 'r1', 'noteId': 'n1', 'file': 'b.m4a'},
          <String, dynamic>{'id': 'r2', 'noteId': 'n1', 'file': ''},
        ],
      });
      expect(index.recordings.length, 1);
      expect(index.recordings.single.fileName, 'a.m4a');
    });

    test('a shape it does not know is an empty index', () {
      expect(() => RecordingsIndex.decode('not json'), throwsFormatException);
      expect(RecordingsIndex.decode('[]').recordings, isEmpty);
      expect(
        RecordingsIndex.fromJson(<String, dynamic>{'recordings': 'x'})
            .recordings,
        isEmpty,
      );
    });
  });

  group('NotesDocument', () {
    test('round trips notes, collections and settings', () {
      final document = NotesDocument(
        notes: <Note>[
          Note(
            id: 'n1',
            title: 't',
            body: 'b',
            collectionId: 'c1',
            created: created,
            updated: created,
          ),
        ],
        collections: <Collection>[
          Collection(id: 'c1', name: 'a', created: _dec1),
        ],
        settings: const AppSettings(
          localeId: 'en-US',
          themeModeName: 'dark',
          uiLanguageName: 'ar',
        ),
      );
      final back = NotesDocument.fromJson(document.toJson());
      expect(back.notes, document.notes);
      expect(back.collections, document.collections);
      expect(back.settings.localeId, 'en-US');
      expect(back.settings.themeModeName, 'dark');
      expect(back.settings.uiLanguageName, 'ar');
    });

    test('a version 1 file has no collections and no settings', () {
      final back = NotesDocument.fromJson(<String, dynamic>{
        'notes': <Object?>[
          <String, dynamic>{'id': 'n1', 'title': 't', 'body': 'b'},
        ],
      });
      expect(back.collections, isEmpty);
      expect(back.settings.localeId, 'ar-EG');
      expect(back.settings.themeModeName, 'system');
      expect(back.settings.uiLanguageName, 'system');
    });

    test(
      'a note pointing at a collection the file does not have keeps the note',
      () {
        final back = NotesDocument.fromJson(<String, dynamic>{
          'notes': <Object?>[
            <String, dynamic>{'id': 'n1', 'collectionId': 'gone'},
          ],
        });
        expect(back.notes.single.id, 'n1');
        expect(back.notes.single.collectionId, isNull);
      },
    );

    test('decode refuses something that is not an object', () {
      expect(() => NotesDocument.decode('[]'), throwsFormatException);
      expect(() => NotesDocument.decode('nonsense'), throwsFormatException);
    });

    test('decode reads a document', () {
      final back = NotesDocument.decode(
        jsonEncode(<String, dynamic>{
          'notes': <Object?>[
            <String, dynamic>{'id': 'n1'},
          ],
        }),
      );
      expect(back.notes.length, 1);
    });
  });

  group('AppSettings', () {
    test('copyWith changes one field at a time', () {
      const settings = AppSettings();
      expect(settings.copyWith(localeId: 'en-GB').localeId, 'en-GB');
      expect(settings.copyWith(localeId: 'en-GB').themeModeName, 'system');
      expect(
        settings.copyWith(themeModeName: 'light').uiLanguageName,
        'system',
      );
    });

    test('an unknown ui language reads back as system', () {
      expect(
        AppSettings.fromJson(<String, dynamic>{'uiLanguage': 'fr'})
            .uiLanguageName,
        'system',
      );
      expect(
        AppSettings.fromJson(<String, dynamic>{'uiLanguage': 'AR'})
            .uiLanguageName,
        'ar',
      );
    });

    test('blank fields fall back to the defaults', () {
      final settings = AppSettings.fromJson(<String, dynamic>{
        'localeId': '   ',
        'themeMode': '',
      });
      expect(settings.localeId, 'ar-EG');
      expect(settings.themeModeName, 'system');
    });
  });

  group('ids', () {
    test('note ids are unique', () {
      final ids = <String>{for (var i = 0; i < 200; i++) newNoteId()};
      expect(ids.length, 200);
    });

    test('collection ids are marked and recording file names end in m4a', () {
      expect(newCollectionId().startsWith('c'), isTrue);
      expect(newRecordingFileName().endsWith('.m4a'), isTrue);
      expect(newRecordingId().startsWith('r'), isTrue);
    });
  });

  group('Note helpers', () {
    test('displayTitle falls back to the first line of the body', () {
      final note = Note(
        id: 'n',
        body: 'line one\nline two',
        created: created,
        updated: created,
      );
      expect(note.displayTitle, 'line one');
      expect(
        Note(id: 'n', created: created, updated: created).displayTitle,
        'Untitled',
      );
    });

    test('previewText flattens the body', () {
      final note = Note(
        id: 'n',
        body: 'a\n\nb   c',
        created: created,
        updated: created,
      );
      expect(note.previewText, 'a b c');
      expect(
        Note(id: 'n', created: created, updated: created).previewText,
        'Empty note',
      );
    });

    test('copyWith keeps the collection unless it is named', () {
      final note = Note(
        id: 'n',
        collectionId: 'c1',
        created: created,
        updated: created,
      );
      expect(note.copyWith(title: 'x').collectionId, 'c1');
      expect(note.copyWith(collectionId: null).collectionId, isNull);
      expect(note.copyWith(collectionId: 'c2').collectionId, 'c2');
    });

    test('isBlank looks past whitespace', () {
      expect(
        Note(
          id: 'n',
          title: ' ',
          body: '\n',
          created: created,
          updated: created,
        ).isBlank,
        isTrue,
      );
      expect(
        Note(id: 'n', title: 'x', created: created, updated: created).isBlank,
        isFalse,
      );
    });
  });
}

final DateTime _dec1 = DateTime(2026, 12, 1);
