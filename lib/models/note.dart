import 'dart:math';

import 'package:flutter/foundation.dart';

/// A single note. Immutable: edits produce a new instance with a new [updated].
@immutable
class Note {
  const Note({
    required this.id,
    this.title = '',
    this.body = '',
    this.pinned = false,
    required this.created,
    required this.updated,
  });

  final String id;
  final String title;
  final String body;
  final bool pinned;
  final DateTime created;
  final DateTime updated;

  bool get isBlank => title.trim().isEmpty && body.trim().isEmpty;

  /// Title if there is one, otherwise the first line of the body.
  String get displayTitle {
    final trimmed = title.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final firstLine = body.trim().split('\n').first.trim();
    if (firstLine.isEmpty) return 'Untitled';
    return firstLine.length > 60 ? '${firstLine.substring(0, 60).trimRight()}…' : firstLine;
  }

  /// One-line preview for the list.
  String get previewText {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return 'Empty note';
    return trimmed.replaceAll(RegExp(r'\s+'), ' ');
  }

  Note copyWith({
    String? title,
    String? body,
    bool? pinned,
    DateTime? updated,
  }) {
    return Note(
      id: id,
      title: title ?? this.title,
      body: body ?? this.body,
      pinned: pinned ?? this.pinned,
      created: created,
      updated: updated ?? this.updated,
    );
  }

  /// Kept compatible with the JSON the web version exports: `pin` is 0/1 and
  /// timestamps are epoch milliseconds.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'body': body,
        'pin': pinned ? 1 : 0,
        'created': created.millisecondsSinceEpoch,
        'updated': updated.millisecondsSinceEpoch,
      };

  factory Note.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final created = _asDate(json['created']);
    return Note(
      id: rawId is String && rawId.trim().isNotEmpty ? rawId : newNoteId(),
      title: (json['title'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      pinned: _asBool(json['pin'] ?? json['pinned']),
      created: created,
      updated: _asDate(json['updated'], fallback: created),
    );
  }

  static bool _asBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final v = value.trim().toLowerCase();
      return v == 'true' || v == '1';
    }
    return false;
  }

  static DateTime _asDate(Object? value, {DateTime? fallback}) {
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    }
    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return parsed;
      final millis = int.tryParse(value.trim());
      if (millis != null) return DateTime.fromMillisecondsSinceEpoch(millis);
    }
    return fallback ?? DateTime.now();
  }

  @override
  bool operator ==(Object other) =>
      other is Note &&
      other.id == id &&
      other.title == title &&
      other.body == body &&
      other.pinned == pinned &&
      other.created == created &&
      other.updated == updated;

  @override
  int get hashCode => Object.hash(id, title, body, pinned, created, updated);
}

final Random _random = Random();

String newNoteId() {
  final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  final salt = _random.nextInt(1 << 20).toRadixString(36).padLeft(4, '0');
  return '$stamp$salt';
}
