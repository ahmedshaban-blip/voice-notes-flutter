import 'dart:io';

import '../l10n/generated/app_localizations.dart';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/recording.dart';

/// Where the recording index and the audio files live. Swappable so tests
/// never touch the filesystem.
abstract interface class RecordingsRepository {
  Future<RecordingsIndex> load();
  Future<void> save(RecordingsIndex index);

  /// Absolute path to write a new recording to.
  Future<String> pathFor(String fileName);

  Future<void> deleteFiles(Iterable<String> fileNames);

  /// File names present on disk, used to clean up after a crash.
  Future<List<String>> listFiles();

  /// Whether the audio behind a recording is still usable, and if not, the
  /// short line the row should show instead of a play button that does
  /// nothing.
  Future<String?> fileProblem(
    String fileName, {
    FileProblemText text = const FileProblemText(),
  });
}

/// The reasons a clip cannot be played, in the language of the interface.
@immutable
class FileProblemText {
  const FileProblemText({
    this.missing = 'The audio file is missing from this phone.',
    this.empty = 'The audio file is empty, so there is nothing to play.',
  });

  factory FileProblemText.of(AppLocalizations l10n) => FileProblemText(
        missing: l10n.audioMissing,
        empty: l10n.audioEmpty,
      );

  final String missing;
  final String empty;

  String unreadable(Object error) => 'The audio file could not be read: $error';
}

/// `recordings.json` next to `notes.json`, audio in an `audio/` folder beside
/// them. Both sit in the app's private support directory.
class FileRecordingsRepository implements RecordingsRepository {
  FileRecordingsRepository({Future<Directory> Function()? directory})
      : _directory = directory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directory;

  static const String indexFileName = 'recordings.json';
  static const String audioFolderName = 'audio';

  Future<Directory> _audioDir() async {
    final dir = await _directory();
    final audio = Directory('${dir.path}/$audioFolderName');
    if (!await audio.exists()) {
      await audio.create(recursive: true);
    }
    return audio;
  }

  @override
  Future<RecordingsIndex> load() async {
    final dir = await _directory();
    final file = File('${dir.path}/$indexFileName');
    if (!await file.exists()) return const RecordingsIndex();
    try {
      return RecordingsIndex.decode(await file.readAsString());
    } catch (error, stack) {
      // Never throw the index away silently: keep the broken file for a look
      // and carry on with the audio that is still on disk.
      debugPrint('Could not read $indexFileName: $error');
      debugPrintStack(stackTrace: stack);
      try {
        await file.copy('${file.path}.corrupt');
      } catch (_) {}
      return const RecordingsIndex();
    }
  }

  @override
  Future<void> save(RecordingsIndex index) async {
    final dir = await _directory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final file = File('${dir.path}/$indexFileName');
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(index.encode(), flush: true);
    await temp.rename(file.path);
  }

  @override
  Future<String> pathFor(String fileName) async {
    final audio = await _audioDir();
    return '${audio.path}/$fileName';
  }

  @override
  Future<void> deleteFiles(Iterable<String> fileNames) async {
    for (final name in fileNames) {
      try {
        final path = await pathFor(name);
        final file = File(path);
        if (await file.exists()) await file.delete();
      } catch (error) {
        debugPrint('Could not delete recording $name: $error');
      }
    }
  }

  @override
  Future<String?> fileProblem(
    String fileName, {
    FileProblemText text = const FileProblemText(),
  }) async {
    try {
      final file = File(await pathFor(fileName));
      if (!await file.exists()) return text.missing;
      if (await file.length() == 0) return text.empty;
      return null;
    } catch (error) {
      return text.unreadable(error);
    }
  }

  @override
  Future<List<String>> listFiles() async {
    final audio = await _audioDir();
    final names = <String>[];
    await for (final entity in audio.list()) {
      if (entity is File) {
        names.add(entity.uri.pathSegments.last);
      }
    }
    return names;
  }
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
