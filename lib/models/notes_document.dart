import 'dart:convert';

import 'note.dart';

/// Everything the app persists: the notes plus the small set of preferences.
class NotesDocument {
  const NotesDocument({this.notes = const <Note>[], this.settings = const AppSettings()});

  final List<Note> notes;
  final AppSettings settings;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'notes': notes.map((n) => n.toJson()).toList(growable: false),
        'settings': settings.toJson(),
      };

  static NotesDocument fromJson(Map<String, dynamic> json) {
    final rawNotes = json['notes'];
    return NotesDocument(
      notes: rawNotes is List
          ? rawNotes
              .whereType<Map>()
              .map((m) => Note.fromJson(m.cast<String, dynamic>()))
              .toList(growable: false)
          : const <Note>[],
      settings: json['settings'] is Map
          ? AppSettings.fromJson((json['settings'] as Map).cast<String, dynamic>())
          : const AppSettings(),
    );
  }

  static NotesDocument decode(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('Expected a JSON object');
    }
    return NotesDocument.fromJson(decoded.cast<String, dynamic>());
  }
}

/// Recognition language plus appearance.
class AppSettings {
  const AppSettings({
    this.localeId = 'ar-EG',
    this.themeModeName = 'system',
  });

  /// BCP-47 tag passed to the recogniser, e.g. `ar-EG`.
  final String localeId;

  /// `system`, `light` or `dark`. Stored as text so the file stays readable.
  final String themeModeName;

  AppSettings copyWith({String? localeId, String? themeModeName}) => AppSettings(
        localeId: localeId ?? this.localeId,
        themeModeName: themeModeName ?? this.themeModeName,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'localeId': localeId,
        'themeMode': themeModeName,
      };

  static AppSettings fromJson(Map<String, dynamic> json) => AppSettings(
        localeId: (json['localeId'] as String?)?.trim().isNotEmpty == true
            ? (json['localeId'] as String).trim()
            : 'ar-EG',
        themeModeName: (json['themeMode'] as String?)?.trim().isNotEmpty == true
            ? (json['themeMode'] as String).trim()
            : 'system',
      );
}
