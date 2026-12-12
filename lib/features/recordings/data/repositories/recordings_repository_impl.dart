import 'package:flutter/foundation.dart';

import 'package:voicenotesflutter/features/recordings/data/datasources/recordings_file_store.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/recordings/domain/repositories/recordings_repository.dart';

/// The recording index and the audio beside it.
///
/// The repository decides what the index means - it decodes it, and a file it
/// cannot read is copied aside and replaced with an empty one rather than
/// overwritten. Where the bytes sit is the store's business.
class FileRecordingsRepository implements RecordingsRepository {
  FileRecordingsRepository({RecordingsFileStore? store})
      : _store = store ?? FileRecordingsStore();

  final RecordingsFileStore _store;

  static const String indexFileName = FileRecordingsStore.defaultIndexFileName;
  static const String audioFolderName = FileRecordingsStore.defaultAudioFolderName;

  @override
  Future<RecordingsIndex> load() async {
    final raw = await _store.readIndex();
    if (raw == null) return const RecordingsIndex();
    try {
      return RecordingsIndex.decode(raw);
    } catch (error, stack) {
      // Never throw the index away silently: keep the broken file for a look
      // and carry on with the audio that is still on disk.
      debugPrint('Could not read $indexFileName: $error');
      debugPrintStack(stackTrace: stack);
      await _store.keepUnreadableCopy();
      return const RecordingsIndex();
    }
  }

  @override
  Future<void> save(RecordingsIndex index) => _store.writeIndex(index.encode());

  @override
  Future<String> pathFor(String fileName) => _store.pathFor(fileName);

  @override
  Future<void> deleteFiles(Iterable<String> fileNames) =>
      _store.deleteFiles(fileNames);

  @override
  Future<List<String>> listFiles() => _store.listFiles();

  @override
  Future<String?> fileProblem(
    String fileName, {
    FileProblemText text = const FileProblemText(),
  }) =>
      _store.problemFor(
        fileName,
        missing: text.missing,
        empty: text.empty,
        unreadable: text.unreadable,
      );
}

/// In-memory repository for tests.
class MemoryRecordingsRepository implements RecordingsRepository {
  MemoryRecordingsRepository([this._index = const RecordingsIndex()]);

  RecordingsIndex _index;
  final Set<String> files = <String>{};
  int saveCount = 0;

  RecordingsIndex get index => _index;

  @override
  Future<RecordingsIndex> load() async => _index;

  @override
  Future<void> save(RecordingsIndex index) async {
    _index = index;
    saveCount++;
  }

  @override
  Future<String> pathFor(String fileName) async {
    files.add(fileName);
    return '/memory/audio/$fileName';
  }

  @override
  Future<void> deleteFiles(Iterable<String> fileNames) async {
    for (final name in fileNames) {
      files.remove(name);
    }
  }

  @override
  Future<List<String>> listFiles() async => files.toList(growable: false);

  @override
  Future<String?> fileProblem(
    String fileName, {
    FileProblemText text = const FileProblemText(),
  }) async =>
      null;
}
