import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:voicenotesflutter/features/notes/data/datasources/notes_document_store.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/notes/domain/repositories/notes_repository.dart';

/// The notes document, as a file.
///
/// The repository owns what a document means: it decodes it, and a file it
/// cannot read is copied aside and replaced with an empty one rather than
/// overwritten. Where the bytes sit is the store's business.
class FileNotesRepository implements NotesRepository {
  FileNotesRepository({NotesDocumentStore? store})
      : _store = store ?? FileNotesDocumentStore();

  final NotesDocumentStore _store;

  static const String fileName = FileNotesDocumentStore.defaultFileName;

  @override
  Future<NotesDocument> load() async {
    final raw = await _store.read();
    if (raw == null) return const NotesDocument();
    try {
      return NotesDocument.decode(raw);
    } catch (error, stack) {
      // Keep the unreadable file instead of overwriting his notes with an
      // empty list, and start clean.
      debugPrint('Could not read $fileName: $error');
      debugPrintStack(stackTrace: stack);
      await _store.keepUnreadableCopy();
      return const NotesDocument();
    }
  }

  @override
  Future<void> save(NotesDocument document) async {
    await _store.write(jsonEncode(document.toJson()));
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
