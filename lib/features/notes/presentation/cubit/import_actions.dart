part of 'notes_cubit.dart';

mixin _ImportActions on Cubit<NotesState>, _Selectors {
  NotesDocument get document;
  void _scheduleSave({bool immediately = false});

  /// Merges notes from a backup file. Notes whose id is already present are
  /// skipped, matching how the web version restores. Returns how many landed.
  int importNotes(Iterable<Note> incoming) =>
      importDocument(NotesDocument(notes: List<Note>.of(incoming)));

  /// Merges a whole document from a backup: collections first, then notes.
  /// Anything whose id is already here is skipped, and a note pointing at a
  /// collection the file did not bring loses the reference instead of the note.
  int importDocument(NotesDocument incoming) {
    final knownCollections = state.collections.map((c) => c.id).toSet();
    final addedCollections = <Collection>[];
    for (final collection in incoming.collections) {
      if (knownCollections.contains(collection.id)) continue;
      knownCollections.add(collection.id);
      addedCollections.add(collection);
    }

    final existing = state.notes.map((n) => n.id).toSet();
    final addedNotes = <Note>[];
    for (final note in incoming.notes) {
      if (existing.contains(note.id)) continue;
      existing.add(note.id);
      final collectionId = note.collectionId;
      addedNotes.add(
        collectionId != null && knownCollections.contains(collectionId)
            ? note
            : note.copyWith(collectionId: null),
      );
    }

    if (addedCollections.isEmpty && addedNotes.isEmpty) return 0;

    emit(
      state.copyWith(
        collections: addedCollections.isEmpty
            ? null
            : <Collection>[...state.collections, ...addedCollections],
        notes: addedNotes.isEmpty
            ? null
            : <Note>[...addedNotes, ...state.notes],
      ),
    );
    _scheduleSave(immediately: true);
    return addedNotes.length;
  }
}
