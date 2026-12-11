import 'dart:convert';

import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';

/// A name that can be used inside the archive and on disk: no folders, no
/// `..`, nothing that could write outside the audio folder.
bool safeFileName(String name) =>
    name.isNotEmpty &&
    !name.contains('/') &&
    !name.contains('\\') &&
    name != '.' &&
    name != '..' &&
    !name.startsWith('.');

String stripByteOrderMark(String raw) =>
    raw.startsWith('\uFEFF') ? raw.substring(1) : raw;

/// Bytes as a person reads them, for the progress line and the messages.
String describeBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

/// Reads every backup shape the app has ever written, and the web version's
/// export:
///   * a plain array of notes (the web app),
///   * `{ "notes": [...] }` (this app, version 1),
///   * `{ "version": 2, "notes": [...], "collections": [...], "settings": {} }`,
///   * the `manifest.json` inside a 1.0.20 ZIP, which is the same object plus
///     a `recordings` list.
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
