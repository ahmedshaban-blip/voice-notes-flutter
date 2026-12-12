import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Where the notes document lives, as bytes and a name.
///
/// The repository decides what a document is; this decides where it sits and
/// how it is written. Keeping the two apart is what lets the repository be
/// tested without a filesystem, and what keeps `dart:io` out of it.
abstract interface class NotesDocumentStore {
  /// The stored text, or null when nothing has been written yet.
  Future<String?> read();

  /// Writes the whole document. An implementation must make this atomic: a
  /// crash halfway through must not leave half a file.
  Future<void> write(String raw);

  /// Keeps a copy of a file that could not be read, so it is never lost.
  Future<void> keepUnreadableCopy();
}

/// One JSON file in the app's private support directory, written atomically
/// (temp file + rename) so a crash mid-save cannot truncate his notes.
class FileNotesDocumentStore implements NotesDocumentStore {
  FileNotesDocumentStore({
    Future<Directory> Function()? directory,
    this.fileName = defaultFileName,
  }) : _directory = directory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directory;
  final String fileName;

  static const String defaultFileName = 'voice_notes.json';

  Future<File> _file() async {
    final dir = await _directory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}/$fileName');
  }

  @override
  Future<String?> read() async {
    final file = await _file();
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<void> write(String raw) async {
    final file = await _file();
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(raw, flush: true);
    await temp.rename(file.path);
  }

  @override
  Future<void> keepUnreadableCopy() async {
    try {
      final file = await _file();
      await file.copy('${file.path}.corrupt');
    } catch (_) {
      // Nothing to keep, or nowhere to keep it: the notes still load empty.
    }
  }
}

/// A store that keeps the document in memory, for tests.
class MemoryNotesDocumentStore implements NotesDocumentStore {
  MemoryNotesDocumentStore([this.raw]);

  String? raw;
  int writes = 0;

  @override
  Future<String?> read() async => raw;

  @override
  Future<void> write(String value) async {
    raw = value;
    writes++;
  }

  @override
  Future<void> keepUnreadableCopy() async {}
}
