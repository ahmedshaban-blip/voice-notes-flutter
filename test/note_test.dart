import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/backup/data/models/backup_decode.dart';

void main() {
  final created = DateTime(2026, 12, 1, 8, 30);
  final updated = DateTime(2026, 12, 2, 9, 15);

  Note sample() => Note(
        id: 'n1',
        title: 'قائمة',
        body: 'حليب\nخبز',
        pinned: true,
        created: created,
        updated: updated,
      );

  test('json round trip keeps every field', () {
    final restored = Note.fromJson(sample().toJson());
    expect(restored, sample());
  });

  test('pin is written as 0/1 so the web version can read it', () {
    expect(sample().toJson()['pin'], 1);
    expect(sample().copyWith(pinned: false).toJson()['pin'], 0);
  });

  test('reads the web version pin and timestamps', () {
    final note = Note.fromJson(<String, dynamic>{
      'id': 'web-1',
      'title': 't',
      'body': 'b',
      'pin': 1,
      'created': created.millisecondsSinceEpoch,
      'updated': updated.millisecondsSinceEpoch,
    });
    expect(note.pinned, isTrue);
    expect(note.created, created);
    expect(note.updated, updated);
  });

  test('missing id gets one, missing dates fall back', () {
    final note = Note.fromJson(<String, dynamic>{'body': 'orphan'});
    expect(note.id, isNotEmpty);
    expect(note.title, isEmpty);
    expect(note.updated, note.created);
  });

  test('displayTitle falls back to the first line', () {
    final note = sample().copyWith(title: '   ');
    expect(note.displayTitle, 'حليب');
  });

  test('document round trip keeps settings', () {
    final document = NotesDocument(
      notes: <Note>[sample()],
      settings: const AppSettings(localeId: 'en-GB', themeModeName: 'dark'),
    );
    final decoded = NotesDocument.decode(jsonEncode(document.toJson()));
    expect(decoded.notes.single, sample());
    expect(decoded.settings.localeId, 'en-GB');
    expect(decoded.settings.themeModeName, 'dark');
  });

  test('backup decoder accepts the plain array the web app exports', () {
    final raw = jsonEncode(<Map<String, dynamic>>[sample().toJson()]);
    final notes = decodeNotesBackup(raw);
    expect(notes.single, sample());
  });

  test('backup decoder accepts an object with notes', () {
    final raw = jsonEncode(<String, dynamic>{
      'notes': <Map<String, dynamic>>[sample().toJson()],
    });
    expect(decodeNotesBackup(raw).single, sample());
  });

  test('backup decoder rejects unrelated json', () {
    expect(() => decodeNotesBackup('{"hello":1}'), throwsFormatException);
    expect(() => decodeNotesBackup('not json'), throwsFormatException);
  });
}
