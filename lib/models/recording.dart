import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

/// One saved dictation: the audio file behind a note, kept so a misheard word
/// can be listened to again or run through the recogniser a second time.
@immutable
class Recording {
  const Recording({
    required this.id,
    required this.noteId,
    required this.fileName,
    required this.durationMs,
    required this.created,
  });

  final String id;
  final String noteId;

  /// Name inside the audio directory, never an absolute path: the app's
  /// support directory changes between installs.
  final String fileName;

  final int durationMs;
  final DateTime created;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'noteId': noteId,
        'file': fileName,
        'ms': durationMs,
        'created': created.millisecondsSinceEpoch,
      };

  factory Recording.fromJson(Map<String, dynamic> json) {
    final fileName = (json['file'] ?? '').toString();
    return Recording(
      id: (json['id'] ?? '').toString().isEmpty
          ? newRecordingId()
          : json['id'].toString(),
      noteId: (json['noteId'] ?? '').toString(),
      fileName: fileName,
      durationMs: json['ms'] is num ? (json['ms'] as num).toInt() : 0,
      created: json['created'] is num
          ? DateTime.fromMillisecondsSinceEpoch((json['created'] as num).toInt())
          : DateTime.now(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Recording &&
      other.id == id &&
      other.noteId == noteId &&
      other.fileName == fileName &&
      other.durationMs == durationMs &&
      other.created == created;

  @override
  int get hashCode => Object.hash(id, noteId, fileName, durationMs, created);
}

/// The index of every saved recording. Kept in its own file so `notes.json`
/// stays exactly what the previous build wrote and can read.
@immutable
class RecordingsIndex {
  const RecordingsIndex({this.recordings = const <Recording>[]});

  static const int currentVersion = 1;

  final List<Recording> recordings;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': currentVersion,
        'recordings': recordings.map((r) => r.toJson()).toList(growable: false),
      };

  /// A missing or unreadable index is not an error: the audio files are still
  /// on disk, and the worst case is a note that shows no recording.
  static RecordingsIndex fromJson(Map<String, dynamic> json) {
    final raw = json['recordings'];
    if (raw is! List) return const RecordingsIndex();
    final seen = <String>{};
    final recordings = <Recording>[];
    for (final item in raw.whereType<Map>()) {
      final recording = Recording.fromJson(item.cast<String, dynamic>());
      if (recording.fileName.isEmpty) continue;
      if (!seen.add(recording.id)) continue;
      recordings.add(recording);
    }
    return RecordingsIndex(recordings: recordings);
  }

  static RecordingsIndex decode(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return const RecordingsIndex();
    return RecordingsIndex.fromJson(decoded.cast<String, dynamic>());
  }

  String encode() => jsonEncode(toJson());
}

final Random _random = Random();

String newRecordingId() {
  final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  final salt = _random.nextInt(1 << 20).toRadixString(36).padLeft(4, '0');
  return 'r$stamp$salt';
}

/// A file name that sorts by time and never collides.
String newRecordingFileName() => '${newRecordingId()}.m4a';
