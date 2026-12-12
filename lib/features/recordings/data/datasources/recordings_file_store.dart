import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// The bytes behind a recording: the index file, the audio folder, and what is
/// actually on the disk.
///
/// Nothing here knows what a recording is. The repository above it decides
/// that, and keeps working the same way whatever this is pointed at.
abstract interface class RecordingsFileStore {
  /// The index text, or null when nothing has been written yet.
  Future<String?> readIndex();

  /// Writes the index atomically: a crash halfway must not leave half a file.
  Future<void> writeIndex(String raw);

  /// Keeps a copy of an index that could not be read.
  Future<void> keepUnreadableCopy();

  /// Absolute path to write a new recording to.
  Future<String> pathFor(String fileName);

  Future<void> deleteFiles(Iterable<String> fileNames);

  /// File names present in the audio folder.
  Future<List<String>> listFiles();

  /// Null when the audio is there and readable, or the problem in one of the
  /// three words the row shows.
  Future<String?> problemFor(
    String fileName, {
    required String missing,
    required String empty,
    required String Function(Object) unreadable,
  });
}

/// `recordings.json` next to `notes.json`, audio in an `audio/` folder beside
/// them. Both sit in the app's private support directory.
class FileRecordingsStore implements RecordingsFileStore {
  FileRecordingsStore({
    Future<Directory> Function()? directory,
    this.indexFileName = defaultIndexFileName,
    this.audioFolderName = defaultAudioFolderName,
  }) : _directory = directory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directory;
  final String indexFileName;
  final String audioFolderName;

  static const String defaultIndexFileName = 'recordings.json';
  static const String defaultAudioFolderName = 'audio';

  Future<File> _indexFile() async {
    final dir = await _directory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}/$indexFileName');
  }

  Future<Directory> _audioDir() async {
    final dir = await _directory();
    final audio = Directory('${dir.path}/$audioFolderName');
    if (!await audio.exists()) {
      await audio.create(recursive: true);
    }
    return audio;
  }

  @override
  Future<String?> readIndex() async {
    final file = await _indexFile();
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<void> writeIndex(String raw) async {
    final file = await _indexFile();
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(raw, flush: true);
    await temp.rename(file.path);
  }

  @override
  Future<void> keepUnreadableCopy() async {
    try {
      final file = await _indexFile();
      await file.copy('${file.path}.corrupt');
    } catch (_) {
      // Nothing to keep, or nowhere to keep it.
    }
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
        final file = File(await pathFor(name));
        if (await file.exists()) await file.delete();
      } catch (error) {
        debugPrint('Could not delete recording $name: $error');
      }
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

  @override
  Future<String?> problemFor(
    String fileName, {
    required String missing,
    required String empty,
    required String Function(Object) unreadable,
  }) async {
    try {
      final file = File(await pathFor(fileName));
      if (!await file.exists()) return missing;
      if (await file.length() == 0) return empty;
      return null;
    } catch (error) {
      return unreadable(error);
    }
  }
}
