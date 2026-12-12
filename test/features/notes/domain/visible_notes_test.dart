import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/usecases/visible_notes.dart';

/// The rule that decides what the list shows, tested on its own rather than
/// through a widget tree.
void main() {
  const useCase = VisibleNotes();
  final base = DateTime(2026, 12, 1, 9);

  Note note(
    String id, {
    String title = '',
    String body = '',
    bool pinned = false,
    String? collectionId,
    int hoursOld = 0,
  }) => Note(
    id: id,
    title: title,
    body: body,
    pinned: pinned,
    collectionId: collectionId,
    created: base,
    updated: base.add(Duration(hours: hoursOld)),
  );

  test('pinned notes come first, then the newest', () {
    final notes = <Note>[
      note('a', title: 'old', hoursOld: 1),
      note('b', title: 'new', hoursOld: 5),
      note('c', title: 'pinned', pinned: true, hoursOld: 0),
    ];
    final visible = useCase(
      notes: notes,
      view: const CollectionView.all(),
      query: '',
    );
    expect(visible.map((n) => n.id), <String>['c', 'b', 'a']);
  });

  test('a collection view holds only its own notes', () {
    final notes = <Note>[
      note('a', collectionId: 'work'),
      note('b', collectionId: 'home'),
      note('c'),
    ];
    expect(
      useCase(
        notes: notes,
        view: CollectionView.collection('work'),
        query: '',
      ).map((n) => n.id),
      <String>['a'],
    );
    expect(
      useCase(
        notes: notes,
        view: const CollectionView.unfiled(),
        query: '',
      ).map((n) => n.id),
      <String>['c'],
    );
  });

  test('the search folds Arabic diacritics and alef forms', () {
    final notes = <Note>[
      note('a', title: 'قائمة', body: 'أحمد اتصل'),
      note('b', title: 'شغل', body: 'تقرير الأسبوع'),
      note('c', title: 'Shopping', body: 'milk and bread'),
    ];
    expect(
      useCase(
        notes: notes,
        view: const CollectionView.all(),
        query: 'احمد',
      ).map((n) => n.id),
      <String>['a'],
    );
    expect(
      useCase(
        notes: notes,
        view: const CollectionView.all(),
        query: 'MILK',
      ).map((n) => n.id),
      <String>['c'],
    );
    expect(
      useCase(notes: notes, view: const CollectionView.all(), query: 'nothing'),
      isEmpty,
    );
  });

  test('a view and a query narrow together', () {
    final notes = <Note>[
      note('a', title: 'report', collectionId: 'work'),
      note('b', title: 'report', collectionId: 'home'),
    ];
    expect(
      useCase(
        notes: notes,
        view: CollectionView.collection('work'),
        query: 'report',
      ).map((n) => n.id),
      <String>['a'],
    );
  });
}
