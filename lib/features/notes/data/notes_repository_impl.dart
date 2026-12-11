import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/notes/domain/repositories/notes_repository.dart';

/// One JSON file in the app's private support directory, written atomically
/// (temp file + rename) so a crash mid-save cannot truncate his notes.
class FileNotesRepository implements NotesRepository {
  FileNotesRepository({Future<Directory> Function()? directory})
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
class MemoryNotesRepository implements NotesRepository {
  MemoryNotesRepository([this._document = const NotesDocument()]);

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
