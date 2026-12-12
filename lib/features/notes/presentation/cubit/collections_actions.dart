part of 'notes_cubit.dart';

mixin _CollectionsActions on Cubit<NotesState>, _Selectors {
  void _scheduleSave({bool immediately = false});
  Collection createCollection(String name) {
    final trimmed = name.trim();
    final now = DateTime.now();
    final collection = Collection(
      id: newCollectionId(),
      name: trimmed.isEmpty ? 'Untitled' : trimmed,
      created: now,
    );
    emit(
      state.copyWith(
        collections: <Collection>[...state.collections, collection],
      ),
    );
    _scheduleSave(immediately: true);
    return collection;
  }

  void renameCollection(String id, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final index = state.collections.indexWhere((c) => c.id == id);
    if (index < 0) return;
    if (state.collections[index].name == trimmed) return;
    final next = List<Collection>.of(state.collections)
      ..[index] = state.collections[index].copyWith(name: trimmed);
    emit(state.copyWith(collections: next));
    _scheduleSave(immediately: true);
  }

  /// Removes the collection. Its notes are never deleted: they lose the
  /// reference and show up under "No collection".
  void deleteCollection(String id) {
    if (collectionById(id) == null) return;
    final collections = state.collections
        .where((c) => c.id != id)
        .toList(growable: false);
    final notes = state.notes
        .map(
          (note) => note.collectionId == id
              ? note.copyWith(collectionId: null)
              : note,
        )
        .toList(growable: false);
    final view = state.view.collectionId == id
        ? const CollectionView.all()
        : state.view;
    emit(state.copyWith(collections: collections, notes: notes, view: view));
    _scheduleSave(immediately: true);
  }

  /// Moves a note into a collection, or out of every collection when [id] is
  /// null.
  void moveNoteToCollection(String noteId, String? id) {
    if (id != null && collectionById(id) == null) return;
    final index = state.notes.indexWhere((n) => n.id == noteId);
    if (index < 0) return;
    if (state.notes[index].collectionId == id) return;
    final next = List<Note>.of(state.notes)
      ..[index] = state.notes[index].copyWith(
        collectionId: id,
        updated: DateTime.now(),
      );
    emit(state.copyWith(notes: next));
    _scheduleSave(immediately: true);
  }
}
