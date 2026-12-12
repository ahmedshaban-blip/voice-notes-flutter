import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/backup/data/datasources/backup_archive.dart';
import 'package:voicenotesflutter/features/backup/data/datasources/backup_service.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/recordings_file_store.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';

/// A backup is the only copy of the notes that leaves the phone. These tests
/// write a real archive to a real folder and read it back, so a change in the
/// container cannot pass unnoticed.
void main() {
  late Directory root;
  late Directory source;
  late FileRecordingsRepository sourceRepo;

  final created = DateTime(2026, 12, 1, 8, 30);

  Recording clip(String id, String noteId, String fileName) => Recording(
    id: id,
    noteId: noteId,
    fileName: fileName,
    durationMs: 4200,
    created: created,
    source: RecordingSource.standalone,
  );

  setUp(() async {
    root = await Directory.systemTemp.createTemp('vn-backup');
    source = Directory('${root.path}/src');
    sourceRepo = FileRecordingsRepository(
      store: FileRecordingsStore(directory: () async => source),
    );
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<void> writeClip(String fileName, String body) async {
    final path = await sourceRepo.pathFor(fileName);
    await File(path).writeAsString(body, flush: true);
  }

  test('a backup carries the notes and the audio, and restores both', () async {
    await writeClip('a.m4a', 'audio-a');
    await writeClip('b.m4a', 'audio-b');

    final document = NotesDocument(
      notes: <Note>[
        Note(
          id: 'n1',
          title: 't',
          body: 'b',
          created: created,
          updated: created,
        ),
      ],
    );
    final target = File('${root.path}/backup.zip');
    final service = BackupService(recordings: sourceRepo);
    final progress = <BackupProgress>[];
    final pack = await service.writeArchive(
      document: document,
      recordings: <Recording>[
        clip('r1', 'n1', 'a.m4a'),
        clip('r2', 'n1', 'b.m4a'),
      ],
      target: target,
      onProgress: progress.add,
    );

    expect(pack.clips, 2);
    expect(pack.missingClips, 0);
    expect(pack.bytes, greaterThan(0));
    expect(pack.file.path, target.path);
    expect(progress.first.label, 'Checking voice clips');
    expect(progress.last.label, 'Packing voice clips');
    expect(progress.last.done, 2);
    expect(progress.last.total, 2);
    expect(progress.last.fraction, 1.0);

    final destination = Directory('${root.path}/dst');
    final restoreService = BackupService(
      recordings: FileRecordingsRepository(
        store: FileRecordingsStore(directory: () async => destination),
      ),
    );
    final restore = await restoreService.readArchive(target);

    expect(restore.legacy, isFalse);
    expect(restore.document.notes.single.title, 't');
    expect(restore.recordings.map((Recording r) => r.id), <String>['r1', 'r2']);
    expect(restore.audioFiles, 2);
    expect(restore.skippedAudio, 0);
    expect(
      await File('${destination.path}/audio/a.m4a').readAsString(),
      'audio-a',
    );
    expect(
      await File('${destination.path}/audio/b.m4a').readAsString(),
      'audio-b',
    );

    // Restoring the same file twice does not copy the audio again.
    final again = await restoreService.readArchive(target);
    expect(again.audioFiles, 0);
    expect(again.recordings.length, 2);
  });

  test('a clip whose audio is gone is counted, not fatal', () async {
    await writeClip('a.m4a', 'audio-a');
    final target = File('${root.path}/backup.zip');
    final pack = await BackupService(recordings: sourceRepo).writeArchive(
      document: const NotesDocument(),
      recordings: <Recording>[
        clip('r1', 'n1', 'a.m4a'),
        clip('r2', 'n1', 'gone.m4a'),
      ],
      target: target,
    );
    expect(pack.clips, 1);
    expect(pack.missingClips, 1);
  });

  test('an empty clip file counts as missing', () async {
    await writeClip('empty.m4a', '');
    final target = File('${root.path}/backup.zip');
    final pack = await BackupService(recordings: sourceRepo).writeArchive(
      document: const NotesDocument(),
      recordings: <Recording>[clip('r1', 'n1', 'empty.m4a')],
      target: target,
    );
    expect(pack.clips, 0);
    expect(pack.missingClips, 1);
  });

  test('an old json backup still restores as notes', () async {
    final file = File('${root.path}/notes.json')
      ..writeAsStringSync(
        jsonEncode(<String, dynamic>{
          'notes': <Object?>[
            <String, dynamic>{'id': 'n1', 'title': 'قديم'},
          ],
        }),
      );
    final restore = await BackupService(recordings: sourceRepo)
        .readArchive(file);
    expect(restore.legacy, isTrue);
    expect(restore.document.notes.single.title, 'قديم');
    expect(restore.recordings, isEmpty);
  });

  test('a byte order mark on a json backup does not stop it', () async {
    final file = File('${root.path}/bom.json')
      ..writeAsStringSync(
        '\uFEFF${jsonEncode(<Object?>[
          <String, dynamic>{'id': 'n1'},
        ])}',
      );
    final restore = await BackupService(recordings: sourceRepo)
        .readArchive(file);
    expect(restore.legacy, isTrue);
    expect(restore.document.notes.single.id, 'n1');
  });

  test('a file that is not a backup is refused', () async {
    final file = File('${root.path}/other.json')
      ..writeAsStringSync('{"other":1}');
    await expectLater(
      BackupService(recordings: sourceRepo).readArchive(file),
      throwsFormatException,
    );
  });

  test('a file that is gone is refused', () async {
    await expectLater(
      BackupService(recordings: sourceRepo)
          .readArchive(File('${root.path}/nope.zip')),
      throwsFormatException,
    );
  });

  test('a zip without a manifest is not a notes backup', () async {
    final file = File('${root.path}/empty.zip');
    final writer = await BackupArchiveWriter.open(file);
    await writer.addBytes('other.txt', utf8.encode('x'));
    await writer.close();
    await expectLater(
      BackupService(recordings: sourceRepo).readArchive(file),
      throwsFormatException,
    );
  });

  group('BackupProgress', () {
    test('a fraction only exists once there is something to count', () {
      expect(const BackupProgress(label: 'x').fraction, isNull);
      expect(
        const BackupProgress(label: 'x', done: 1, total: 4).fraction,
        0.25,
      );
      expect(const BackupProgress(label: 'x', done: 9, total: 4).fraction, 1.0);
    });

    test('the line under the bar reads like a sentence', () {
      expect(const BackupProgress(label: 'Packing').detail, 'Packing');
      expect(
        const BackupProgress(label: 'Packing', done: 1, total: 3).detail,
        'Packing 1 of 3',
      );
      expect(
        const BackupProgress(
          label: 'Packing',
          done: 1,
          total: 3,
          bytes: 2048,
        ).detail,
        'Packing 1 of 3 · 2 KB',
      );
    });
  });
}
