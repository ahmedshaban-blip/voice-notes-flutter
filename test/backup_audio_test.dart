import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/backup/data/datasources/backup_archive.dart';
import 'package:voicenotesflutter/features/backup/data/datasources/backup_service.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/recordings_file_store.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';

/// A backup has to carry the audio, not only the words: the clips are the part
/// that cannot be typed again. These tests pack a real phone folder, read the
/// file back into a second, empty one, and check the clip is there and playable.
void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('voice-notes-backup-');
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  /// A phone's audio folder, pointed at a temp folder instead of the app's.
  FileRecordingsRepository phone(String name) {
    final directory = Directory('${root.path}/$name');
    return FileRecordingsRepository(
      store: FileRecordingsStore(directory: () async => directory),
    );
  }

  Future<NotesCubit> phoneController(String name) async {
    final controller = NotesCubit(
      store: MemoryNotesRepository(),
      recordingsRepository: phone(name),
    );
    await controller.load();
    return controller;
  }

  /// Writes real bytes into the audio folder and puts the clip in the index,
  /// the way the Record button does.
  Future<Recording> addClip(
    NotesCubit controller, {
    required String noteId,
    required String fileName,
    required List<int> bytes,
    String? id,
    RecordingSource source = RecordingSource.standalone,
  }) async {
    final path = await controller.newRecordingPath(fileName);
    await File(path).writeAsBytes(bytes, flush: true);
    final recording = Recording(
      id: id ?? 'r-$fileName',
      noteId: noteId,
      fileName: fileName,
      durationMs: 4200,
      created: DateTime(2026, 12, 11, 8),
      source: source,
    );
    await controller.addRecording(recording);
    return recording;
  }

  /// A few kilobytes that compress badly on purpose, so a broken copy shows.
  List<int> clipBytes(int length) =>
      List<int>.generate(length, (i) => (i * 37 + 11) % 251);

  group('backup file', () {
    test('carries the notes and the audio in one file', () async {
      final controller = await phoneController('phone');
      addTearDown(controller.close);
      final note = controller.createNote();
      controller.editNote(note.id, title: 'With a clip', body: 'text');
      final bytes = clipBytes(4096);
      await addClip(
        controller,
        noteId: note.id,
        fileName: 'r1.m4a',
        bytes: bytes,
      );
      await controller.flush();

      final target = File('${root.path}/backup.zip');
      final progress = <BackupProgress>[];
      final pack = await BackupService(recordings: phone('phone')).writeArchive(
        document: controller.document,
        recordings: controller.recordings,
        target: target,
        onProgress: progress.add,
      );

      expect(pack.clips, 1);
      expect(pack.missingClips, 0);
      expect(pack.bytes, greaterThan(bytes.length));
      // The progress line has something to say, and it ends on the last clip.
      expect(progress, isNotEmpty);
      expect(progress.last.done, 1);
      expect(progress.last.total, 1);
      expect(progress.last.fraction, 1.0);

      final archive = await BackupArchive.open(target);
      addTearDown(archive.close);
      expect(
        archive.names,
        containsAll(<String>['manifest.json', 'audio/r1.m4a']),
      );

      final manifest = jsonDecode(
        utf8.decode(await archive.readBytes('manifest.json')),
      ) as Map<String, dynamic>;
      expect(manifest['format'], 'voice-notes-backup');
      expect(manifest['notes'], hasLength(1));
      expect((manifest['recordings'] as Map)['recordings'], hasLength(1));
      expect(await archive.readBytes('audio/r1.m4a'), bytes);
    });

    test('is a ZIP the phone can hand to any file manager', () async {
      final controller = await phoneController('phone');
      addTearDown(controller.close);
      final note = controller.createNote();
      await addClip(
        controller,
        noteId: note.id,
        fileName: 'r1.m4a',
        bytes: clipBytes(512),
      );

      final target = File('${root.path}/backup.zip');
      await BackupService(recordings: phone('phone')).writeArchive(
        document: controller.document,
        recordings: controller.recordings,
        target: target,
      );

      final head = await target.openRead(0, 4).first;
      expect(BackupArchive.looksLikeZip(head), isTrue);
      // A JSON file from an older build is not a ZIP, and must not be read as
      // one.
      expect(BackupArchive.looksLikeZip(utf8.encode('{"notes":[]}')), isFalse);
    });

    test('leaves out a clip whose file is gone, and says how many', () async {
      final controller = await phoneController('phone');
      addTearDown(controller.close);
      final note = controller.createNote();
      await addClip(
        controller,
        noteId: note.id,
        fileName: 'r1.m4a',
        bytes: clipBytes(256),
      );
      await controller.addRecording(
        Recording(
          id: 'r-gone',
          noteId: note.id,
          fileName: 'gone.m4a',
          durationMs: 1000,
          created: DateTime(2026, 12, 11, 9),
        ),
      );

      final target = File('${root.path}/backup.zip');
      final pack = await BackupService(recordings: phone('phone')).writeArchive(
        document: controller.document,
        recordings: controller.recordings,
        target: target,
      );

      expect(pack.clips, 1);
      expect(pack.missingClips, 1);
      final archive = await BackupArchive.open(target);
      addTearDown(archive.close);
      expect(archive.has('audio/r1.m4a'), isTrue);
      expect(archive.has('audio/gone.m4a'), isFalse);
    });
  });

  group('restore', () {
    test('puts the clips back, and they play again', () async {
      final original = await phoneController('phone');
      addTearDown(original.close);
      final note = original.createNote();
      original.editNote(note.id, title: 'With a clip', body: 'text');
      final bytes = clipBytes(6000);
      await addClip(
        original,
        noteId: note.id,
        fileName: 'r1.m4a',
        bytes: bytes,
      );
      await original.flush();

      final target = File('${root.path}/backup.zip');
      await BackupService(recordings: phone('phone')).writeArchive(
        document: original.document,
        recordings: original.recordings,
        target: target,
      );

      // A fresh install: nothing on it yet.
      final restoredPhone = phone('restored');
      final backup = await BackupService(recordings: restoredPhone)
          .readArchive(target);
      expect(backup.legacy, isFalse);
      expect(backup.audioFiles, 1);
      expect(backup.skippedAudio, 0);
      expect(backup.document.notes.single.title, 'With a clip');
      expect(backup.recordings.single.fileName, 'r1.m4a');

      final fresh = NotesCubit(
        store: MemoryNotesRepository(),
        recordingsRepository: restoredPhone,
      );
      addTearDown(fresh.close);
      await fresh.load();
      expect(fresh.importDocument(backup.document), 1);
      expect(await fresh.importRecordings(backup.recordings), 1);

      final clip = fresh.latestRecordingFor(note.id);
      expect(clip, isNotNull);
      expect(clip!.fileName, 'r1.m4a');
      expect(clip.isStandalone, isTrue);
      // No "audio is missing" line on the row: the file is back.
      expect(await fresh.fileProblem(clip), isNull);
      expect(
        await File(await restoredPhone.pathFor('r1.m4a')).readAsBytes(),
        bytes,
      );
      // The index on disk knows the clip, so a restart keeps it.
      expect((await restoredPhone.load()).recordings.single.id, clip.id);
    });

    test('restoring the same file twice does not double the clips', () async {
      final original = await phoneController('phone');
      addTearDown(original.close);
      final note = original.createNote();
      await addClip(
        original,
        noteId: note.id,
        fileName: 'r1.m4a',
        bytes: clipBytes(300),
      );

      final target = File('${root.path}/backup.zip');
      await BackupService(recordings: phone('phone')).writeArchive(
        document: original.document,
        recordings: original.recordings,
        target: target,
      );

      final restoredPhone = phone('restored');
      final service = BackupService(recordings: restoredPhone);
      final fresh = NotesCubit(
        store: MemoryNotesRepository(),
        recordingsRepository: restoredPhone,
      );
      addTearDown(fresh.close);
      await fresh.load();

      final first = await service.readArchive(target);
      expect(fresh.importDocument(first.document), 1);
      expect(await fresh.importRecordings(first.recordings), 1);

      final second = await service.readArchive(target);
      expect(fresh.importDocument(second.document), 0);
      expect(await fresh.importRecordings(second.recordings), 0);
      expect(fresh.recordings, hasLength(1));
    });

    test('a clip whose note is not here is not restored', () async {
      final controller = await phoneController('phone');
      addTearDown(controller.close);
      await controller.load();

      final landed = await controller.importRecordings(<Recording>[
        Recording(
          id: 'r-orphan',
          noteId: 'a-note-from-another-phone',
          fileName: 'r-orphan.m4a',
          durationMs: 1000,
          created: DateTime(2026, 12, 11, 9),
        ),
      ]);
      expect(landed, 0);
      expect(controller.recordings, isEmpty);
    });
  });

  group('older backups', () {
    test('a JSON backup from 1.0.19 still restores, notes only', () async {
      final legacy = File('${root.path}/voice-notes-2026-12-09.json');
      await legacy.writeAsString(
        jsonEncode(<String, dynamic>{
          'version': 2,
          'notes': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'n-old',
              'title': 'Old note',
              'body': 'from the old backup',
              'pin': 0,
              'created': 1765000000000,
              'updated': 1765000000000,
            },
          ],
          'collections': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'c-old',
              'name': 'Work',
              'created': 1765000000000,
            },
          ],
          'settings': <String, dynamic>{
            'localeId': 'ar-EG',
            'themeMode': 'dark',
          },
        }),
      );

      final service = BackupService(recordings: phone('restored'));
      final backup = await service.readArchive(legacy);

      expect(backup.legacy, isTrue);
      expect(backup.recordings, isEmpty);
      expect(backup.audioFiles, 0);
      expect(backup.document.notes.single.body, 'from the old backup');
      expect(backup.document.collections.single.name, 'Work');
      expect(backup.document.settings.localeId, 'ar-EG');

      final controller = NotesCubit(
        store: MemoryNotesRepository(),
        recordingsRepository: phone('restored'),
      );
      addTearDown(controller.close);
      await controller.load();
      expect(controller.importDocument(backup.document), 1);
      expect(await controller.importRecordings(backup.recordings), 0);
      expect(controller.notes.single.id, 'n-old');
    });

    test('the web app export (a plain array) still reads', () async {
      final legacy = File('${root.path}/notes.json');
      await legacy.writeAsString(
        '\uFEFF${jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{'id': 'n-web', 'title': 'From the web app', 'body': 'still here', 'pin': 1, 'created': 1765000000000, 'updated': 1765000000000},
        ])}',
      );

      final backup = await BackupService(recordings: phone('restored'))
          .readArchive(legacy);
      expect(backup.legacy, isTrue);
      expect(backup.document.notes.single.pinned, isTrue);
      expect(backup.document.notes.single.body, 'still here');
    });

    test('a ZIP that is not a notes backup is refused', () async {
      final other = File('${root.path}/holiday-photos.zip');
      final writer = await BackupArchiveWriter.open(other);
      await writer.addBytes('readme.txt', utf8.encode('not notes'));
      await writer.close();

      await expectLater(
        BackupService(recordings: phone('restored')).readArchive(other),
        throwsFormatException,
      );
    });

    test('a file that is neither JSON nor a ZIP is refused', () async {
      final junk = File('${root.path}/notes.txt');
      await junk.writeAsString('just some text');
      await expectLater(
        BackupService(recordings: phone('restored')).readArchive(junk),
        throwsFormatException,
      );
    });
  });
}
