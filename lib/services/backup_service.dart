import 'dart:convert';
import 'dart:io';

import 'package:flutter_file_dialog/flutter_file_dialog.dart';

import '../models/note.dart';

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

  Future<BackupResult> save(List<Note> notes) async {
    final payload = const JsonEncoder.withIndent('  ')
        .convert(notes.map((note) => note.toJson()).toList(growable: false));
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
  Future<List<Note>?> pickBackup() async {
    final path = await FlutterFileDialog.pickFile(
      params: const OpenFileDialogParams(
        mimeTypesFilter: _jsonMimeTypes,
        localOnly: false,
      ),
    );
    if (path == null) return null;
    final raw = await File(path).readAsString();
    return decodeNotesBackup(raw);
  }

  static String _dateStamp(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}';
  }
}

/// Accepts both shapes: the plain array the web version exports, and the
/// `{ "notes": [...] }` object this app can also read.
List<Note> decodeNotesBackup(String raw) {
  final decoded = jsonDecode(raw);
  final List<Object?> items;
  if (decoded is List) {
    items = decoded;
  } else if (decoded is Map && decoded['notes'] is List) {
    items = decoded['notes'] as List;
  } else {
    throw const FormatException('Not a notes backup');
  }
  return items
      .whereType<Map>()
      .map((item) => Note.fromJson(item.cast<String, dynamic>()))
      .toList(growable: false);
}
