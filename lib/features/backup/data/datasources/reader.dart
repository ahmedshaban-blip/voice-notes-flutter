part of 'backup_service.dart';

mixin _Reader on Object {
  RecordingsRepository get recordings;
  RecordingsRepository get _audio;

  /// Reads a backup: a ZIP with the audio, or the JSON file the builds before
  /// 1.0.20 wrote. Throws [FormatException] when it is neither.
  Future<BackupRestore> readArchive(
    File file, {
    void Function(BackupProgress progress)? onProgress,
    BackupLabels labels = const BackupLabels(),
  }) async {
    if (!await file.exists()) {
      throw const FormatException('That file is not on this phone any more.');
    }
    if (!BackupArchive.looksLikeZip(await _readHead(file, 4))) {
      return BackupRestore(
        document: decodeBackup(stripByteOrderMark(await file.readAsString())),
        legacy: true,
      );
    }

    final archive = await BackupArchive.open(file);
    try {
      if (!archive.has(_manifestName)) {
        throw const FormatException('Not a notes backup');
      }
      final decoded = jsonDecode(
        utf8.decode(
          await archive.readBytes(_manifestName),
          allowMalformed: true,
        ),
      );
      if (decoded is! Map) throw const FormatException('Not a notes backup');
      final manifest = decoded.cast<String, dynamic>();
      final document = NotesDocument.fromJson(manifest);
      final index = manifest['recordings'] is Map
          ? RecordingsIndex.fromJson(
              (manifest['recordings'] as Map).cast<String, dynamic>(),
            )
          : const RecordingsIndex();

      final repository = _audio;
      final restored = <Recording>[];
      var unpacked = 0;
      var skipped = 0;
      var bytes = 0;
      var done = 0;
      onProgress?.call(
        BackupProgress(
          label: labels.unpacking,
          done: 0,
          total: index.recordings.length,
        ),
      );
      for (final recording in index.recordings) {
        done++;
        if (!safeFileName(recording.fileName) ||
            !archive.has('$_audioFolder/${recording.fileName}')) {
          skipped++;
        } else {
          try {
            final target = File(await repository.pathFor(recording.fileName));
            final there = await target.exists() && await target.length() > 0;
            if (!there) {
              await target.parent.create(recursive: true);
              await archive.extractTo(
                '$_audioFolder/${recording.fileName}',
                target,
              );
              unpacked++;
              bytes += await target.length();
            }
            restored.add(recording);
          } catch (error) {
            debugPrint('Could not unpack ${recording.fileName}: $error');
            skipped++;
          }
        }
        onProgress?.call(
          BackupProgress(
            label: labels.unpacking,
            done: done,
            total: index.recordings.length,
            bytes: bytes,
          ),
        );
      }
      return BackupRestore(
        document: document,
        recordings: restored,
        audioFiles: unpacked,
        skippedAudio: skipped,
      );
    } finally {
      await archive.close();
    }
  }
}
