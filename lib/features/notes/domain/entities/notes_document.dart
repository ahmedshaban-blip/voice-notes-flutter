import 'dart:convert';

import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';

/// Everything the app persists: the notes, the collections they sit in, and the
/// small set of preferences.
class NotesDocument {
  const NotesDocument({
    this.notes = const <Note>[],
    this.collections = const <Collection>[],
    this.settings = const AppSettings(),
  });

  /// The file format this build writes. Version 1 had no collections.
  static const int currentVersion = 2;

  final List<Note> notes;
  final List<Collection> collections;
  final AppSettings settings;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': currentVersion,
    'notes': notes.map((n) => n.toJson()).toList(growable: false),
    'collections': collections.map((c) => c.toJson()).toList(growable: false),
    'settings': settings.toJson(),
  };

  /// Reads any version the app has ever written. A version 1 file has no
  /// collections, and its notes simply have none; a note pointing at a
  /// collection that is not in the file is kept and loses the reference rather
  /// than disappearing.
  static NotesDocument fromJson(Map<String, dynamic> json) {
    final rawNotes = json['notes'];
    final rawCollections = json['collections'];
    final collections = rawCollections is List
        ? rawCollections
              .whereType<Map>()
              .map((m) => Collection.fromJson(m.cast<String, dynamic>()))
              .toList(growable: false)
        : const <Collection>[];
    final known = collections.map((c) => c.id).toSet();

    final notes = rawNotes is List
        ? rawNotes
              .whereType<Map>()
              .map((m) {
                final note = Note.fromJson(m.cast<String, dynamic>());
                final id = note.collectionId;
                if (id == null || known.contains(id)) return note;
                return note.copyWith(collectionId: null);
              })
              .toList(growable: false)
        : const <Note>[];

    return NotesDocument(
      notes: notes,
      collections: collections,
      settings: json['settings'] is Map
          ? AppSettings.fromJson(
              (json['settings'] as Map).cast<String, dynamic>(),
            )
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
    this.uiLanguageName = 'system',
  });

  /// BCP-47 tag passed to the recogniser, e.g. `ar-EG`. This is the language
  /// the phone listens for, not the language the app is written in.
  final String localeId;

  /// `system`, `light` or `dark`. Stored as text so the file stays readable.
  final String themeModeName;

  /// The language of the interface itself: `system`, `en` or `ar`. A file
  /// written before this field existed reads back as `system`, which is what
  /// those builds showed anyway.
  final String uiLanguageName;

  AppSettings copyWith({
    String? localeId,
    String? themeModeName,
    String? uiLanguageName,
  }) => AppSettings(
    localeId: localeId ?? this.localeId,
    themeModeName: themeModeName ?? this.themeModeName,
    uiLanguageName: uiLanguageName ?? this.uiLanguageName,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'localeId': localeId,
    'themeMode': themeModeName,
    'uiLanguage': uiLanguageName,
  };

  static AppSettings fromJson(Map<String, dynamic> json) => AppSettings(
    localeId: (json['localeId'] as String?)?.trim().isNotEmpty == true
        ? (json['localeId'] as String).trim()
        : 'ar-EG',
    themeModeName: (json['themeMode'] as String?)?.trim().isNotEmpty == true
        ? (json['themeMode'] as String).trim()
        : 'system',
    uiLanguageName: _uiLanguage(json['uiLanguage']),
  );

  static String _uiLanguage(Object? value) {
    final name = (value as String?)?.trim().toLowerCase();
    if (name == 'en' || name == 'ar') return name!;
    return 'system';
  }
}
