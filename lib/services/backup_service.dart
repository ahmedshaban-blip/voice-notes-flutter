import 'dart:convert';
import 'dart:io';

import 'package:flutter_file_dialog/flutter_file_dialog.dart';

import '../models/note.dart';
import '../models/notes_document.dart';

class BackupResult {
  const BackupResult._({this.fileName, this.cancelled = false});

  const BackupResult.cancelled() : this._(cancelled: true);
  const BackupResult.saved(String name) : this._(fileName: name);

  final String? fileName;
  final bool cancelled;
}

/// Backup and restore through the Android system file dialogs (SAF), so the
/// JSON lands wherever he chooses, usually Downloads, and can be read back.
class BackupService {
  const BackupService();

  static const List<String> _jsonMimeTypes = <String>[
    'application/json',
    'text/plain',
  ];

  /// Writes the whole document: notes, the collections they sit in, and the
  /// preferences. The shape keeps `notes` as a plain list, so a backup taken
  /// here still restores in the older build, which only ever reads `notes`.
  Future<BackupResult> save(NotesDocument document) async {
    final payload =
        const JsonEncoder.withIndent('  ').convert(document.toJson());
    final fileName = 'voice-notes-${_dateStamp(DateTime.now())}.json';
    final path = await FlutterFileDialog.saveFile(
      params: SaveFileDialogParams(
        data: utf8.encode(payload),
        fileName: fileName,
        mimeTypesFilter: _jsonMimeTypes,
      ),
    );
    if (path == null) return const BackupResult.cancelled();
    return BackupResult.saved(fileName);
  }

  /// Returns null when he cancels. Throws [FormatException] when the file is
  /// not a notes backup.
  Future<NotesDocument?> pickBackup() async {
    final path = await FlutterFileDialog.pickFile(
      params: const OpenFileDialogParams(
        mimeTypesFilter: _jsonMimeTypes,
        localOnly: false,
      ),
    );
    if (path == null) return null;
    final raw = await File(path).readAsString();
    return decodeBackup(raw);
  }

  static String _dateStamp(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}';
  }
}

/// Reads every backup shape the app has ever written, and the web version's
/// export:
///   * a plain array of notes (the web app),
///   * `{ "notes": [...] }` (this app, version 1),
///   * `{ "version": 2, "notes": [...], "collections": [...], "settings": {} }`.
NotesDocument decodeBackup(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is List) {
    return NotesDocument(notes: _notesFrom(decoded));
  }
  if (decoded is Map && decoded['notes'] is List) {
    return NotesDocument.fromJson(decoded.cast<String, dynamic>());
  }
  throw const FormatException('Not a notes backup');
}

/// The notes of a backup, whatever else the file carries.
List<Note> decodeNotesBackup(String raw) => decodeBackup(raw).notes;

List<Note> _notesFrom(List<Object?> items) => items
    .whereType<Map>()
    .map((item) => Note.fromJson(item.cast<String, dynamic>()))
    .toList(growable: false);
