part of 'backup_service.dart';

mixin _Writer on Object {
  RecordingsRepository? get recordings;
  RecordingsRepository get _audio;
  /// Packs [document] and the audio of [recordings] into [target]. A clip whose
  /// file is not on the phone any more is left out and counted, instead of
  /// failing the whole backup.
  Future<BackupPack> writeArchive({
    required NotesDocument document,
    List<Recording> recordings = const <Recording>[],
    required File target,
    void Function(BackupProgress progress)? onProgress,
    BackupLabels labels = const BackupLabels(),
  }) async {
    final repository = _audio;
    final packed = <Recording>[];
    final sources = <String, File>{};
    var missing = 0;
    var total = 0;

    onProgress?.call(BackupProgress(label: labels.checking));
    for (final recording in recordings) {
      final name = recording.fileName;
      if (!safeFileName(name)) {
        missing++;
        continue;
      }
      try {
        final file = File(await repository.pathFor(name));
        if (!await file.exists() || await file.length() == 0) {
          missing++;
          continue;
        }
        total += await file.length();
        sources[name] = file;
        packed.add(recording);
      } catch (error) {
        debugPrint('Could not read the audio of ${recording.id}: $error');
        missing++;
      }
    }
    if (total > _maxAudioBytes) {
      throw BackupArchiveException(
        'The voice clips add up to ${describeBytes(total)}, more than one backup '
        'can hold comfortably. Delete a few long clips, or back up the notes only.',
      );
    }

    final writer = await BackupArchiveWriter.open(target);
    var failed = false;
    try {
      await writer.addBytes(
        _manifestName,
        utf8.encode(_manifest(document, packed)),
      );
      var done = 0;
      var bytes = 0;
      onProgress?.call(
        BackupProgress(label: labels.packing, done: 0, total: packed.length),
      );
      for (final recording in packed) {
        final file = sources[recording.fileName]!;
        await writer.addFile('$_audioFolder/${recording.fileName}', file);
        done++;
        bytes += await file.length();
        onProgress?.call(
          BackupProgress(
            label: labels.packing,
            done: done,
            total: packed.length,
            bytes: bytes,
          ),
        );
      }
      await writer.close();
    } catch (_) {
      failed = true;
      rethrow;
    } finally {
      if (failed) {
        try {
          await writer.close();
        } catch (_) {}
      }
    }
    return BackupPack(
      file: target,
      bytes: await target.length(),
      clips: packed.length,
      missingClips: missing,
    );
  }
}
