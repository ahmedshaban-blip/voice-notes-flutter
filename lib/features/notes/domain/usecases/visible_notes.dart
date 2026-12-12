import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';

/// Which notes the list shows, and in what order.
///
/// This is a business rule, not a rendering detail: which notes a view holds,
/// what a search matches (Arabic is searched without its diacritics and with
/// its alef forms folded), and that a pinned note comes first and the rest are
/// newest first. It lived in the cubit, where it could only be tested through
/// a whole widget tree.
class VisibleNotes {
  const VisibleNotes();

  List<Note> call({
    required List<Note> notes,
    required CollectionView view,
    required String query,
  }) {
    final needle = normalizeForSearch(query);
    final matched = <Note>[
      for (final note in notes)
        if (_inView(note, view) &&
            (needle.isEmpty ||
                normalizeForSearch('${note.title} ${note.body}')
                    .contains(needle)))
          note,
    ];
    matched.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updated.compareTo(a.updated);
    });
    return matched;
  }

  bool _inView(Note note, CollectionView view) {
    switch (view.scope) {
      case CollectionScope.all:
        return true;
      case CollectionScope.unfiled:
        return note.collectionId == null;
      case CollectionScope.collection:
        return note.collectionId == view.collectionId;
    }
  }
}
