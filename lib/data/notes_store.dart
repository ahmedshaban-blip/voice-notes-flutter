import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/notes_document.dart';

/// Where notes live. Swappable so tests never touch the filesystem.
abstract interface class NotesStore {
  Future<NotesDocument> load();
  Future<void> save(NotesDocument document);
}

/// One JSON file in the app's private support directory, written atomically
/// (temp file + rename) so a crash mid-save cannot truncate his notes.
class FileNotesStore implements NotesStore {
  FileNotesStore({Future<Directory> Function()? directory})
      : _directory = directory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directory;

  static const String fileName = 'voice_notes.json';

  Future<File> _file() async {
    final dir = await _directory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}/$fileName');
  }

  @override
  Future<NotesDocument> load() async {
    final file = await _file();
    if (!await file.exists()) return const NotesDocument();
    try {
      return NotesDocument.decode(await file.readAsString());
    } catch (error, stack) {
      // Keep the unreadable file instead of overwriting his notes with an
      // empty list, and start clean.
      debugPrint('Could not read $fileName: $error');
      debugPrintStack(stackTrace: stack);
      try {
        await file.copy('${file.path}.corrupt');
      } catch (_) {}
      return const NotesDocument();
    }
  }

  @override
  Future<void> save(NotesDocument document) async {
    final file = await _file();
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(
      jsonEncode(document.toJson()),
      flush: true,
    );
    await temp.rename(file.path);
  }
}

/// In-memory store for widget tests.
class MemoryNotesStore implements NotesStore {
  MemoryNotesStore([this._document = const NotesDocument()]);

  NotesDocument _document;
  int saveCount = 0;

  NotesDocument get document => _document;

  @override
  Future<NotesDocument> load() async => _document;

  @override
  Future<void> save(NotesDocument document) async {
    _document = document;
    saveCount++;
  }
}
