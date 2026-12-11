import 'package:flutter/foundation.dart';

import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';

/// Where the notes are in their life: still being read from the phone, ready,
/// or carrying a failure worth showing.
enum NotesStatus { loading, ready, error }

/// Everything the notes screens draw, in one immutable object.
///
/// The app used to keep these as loose fields on a ChangeNotifier. A single
/// state means a rebuild always sees the notes, the open collection, the query
/// and the settings as they were at the same moment, never half of one change
/// and half of another.
@immutable
sealed class NotesState {
  const NotesState({
    required this.status,
    this.notes = const <Note>[],
    this.collections = const <Collection>[],
    this.recordings = const <Recording>[],
    this.view = const CollectionView.all(),
    this.query = '',
    this.selectedId,
    this.settings = const AppSettings(),
    this.lastSavedAt,
    this.saveError,
  });

  final NotesStatus status;
  final List<Note> notes;
  final List<Collection> collections;
  final List<Recording> recordings;

  /// Which notes the list is showing.
  final CollectionView view;

  /// What is in the search field.
  final String query;

  /// The open note, if there is one.
  final String? selectedId;

  final AppSettings settings;
  final DateTime? lastSavedAt;

  /// The last save failure, in words a line can show, or null.
  final String? saveError;

  NotesState copyWith({
    NotesStatus? status,
    List<Note>? notes,
    List<Collection>? collections,
    List<Recording>? recordings,
    CollectionView? view,
    String? query,
    Object? selectedId = _keep,
    AppSettings? settings,
    Object? lastSavedAt = _keep,
    Object? saveError = _keep,
  }) {
    final next = status ?? this.status;
    return switch (next) {
      NotesStatus.loading => NotesLoading(),
      NotesStatus.error => NotesFailed(
          (saveError == _keep ? this.saveError : saveError as String?) ??
              'Could not save',
          notes: notes ?? this.notes,
          collections: collections ?? this.collections,
          recordings: recordings ?? this.recordings,
          view: view ?? this.view,
          query: query ?? this.query,
          selectedId:
              identical(selectedId, _keep) ? this.selectedId : selectedId as String?,
          settings: settings ?? this.settings,
          lastSavedAt: identical(lastSavedAt, _keep)
              ? this.lastSavedAt
              : lastSavedAt as DateTime?,
        ),
      NotesStatus.ready => NotesReady(
          notes: notes ?? this.notes,
          collections: collections ?? this.collections,
          recordings: recordings ?? this.recordings,
          view: view ?? this.view,
          query: query ?? this.query,
          selectedId:
              identical(selectedId, _keep) ? this.selectedId : selectedId as String?,
          settings: settings ?? this.settings,
          lastSavedAt: identical(lastSavedAt, _keep)
              ? this.lastSavedAt
              : lastSavedAt as DateTime?,
        ),
    };
  }
}

const Object _keep = Object();

/// Nothing has been read from the phone yet.
final class NotesLoading extends NotesState {
  const NotesLoading()
      : super(status: NotesStatus.loading, lastSavedAt: null);
}

/// The notes are on screen.
final class NotesReady extends NotesState {
  const NotesReady({
    super.notes,
    super.collections,
    super.recordings,
    super.view,
    super.query,
    super.selectedId,
    super.settings,
    super.lastSavedAt,
  }) : super(status: NotesStatus.ready);
}

/// Something the user has to see: the notes are still there, the save failed.
final class NotesFailed extends NotesState {
  const NotesFailed(
    this.reason, {
    super.notes,
    super.collections,
    super.recordings,
    super.view,
    super.query,
    super.selectedId,
    super.settings,
    super.lastSavedAt,
  }) : super(status: NotesStatus.error, saveError: reason);

  final String reason;
}
