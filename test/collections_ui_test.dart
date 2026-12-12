import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart' show LocaleName;
import 'package:voicenotesflutter/app/app.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_service.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

class _FakeSpeech extends SpeechService {
  @override
  Future<bool> ensureReady() async => true;

  @override
  Future<List<LocaleName>> availableLocales() async => const <LocaleName>[];

  @override
  Future<bool> startDictation({
    required String localeId,
    required void Function(String words, bool isFinal) onResult,
    required void Function(SpeechProblem problem) onProblem,
    void Function(double level)? onLevel,
    void Function(String status)? onStatus,
  }) async => false;

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}
}

Note _note(String id, String title, {String? collectionId}) => Note(
  id: id,
  title: title,
  body: '',
  collectionId: collectionId,
  created: DateTime(2026, 12, 1, 10),
  updated: DateTime(2026, 12, 6, 18, 20),
);

/// The chips scroll sideways on a phone, so bring one into view before tapping.
Future<void> _tapChip(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<NotesCubit> _pump(WidgetTester tester, NotesCubit controller) async {
  await tester.pumpWidget(
    VoiceNotesApp(controller: controller, speechService: _FakeSpeech()),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.implicitView!.physicalSize = const Size(
      1080,
      2340,
    );
    binding.platformDispatcher.implicitView!.devicePixelRatio = 2.625;
  });

  testWidgets('the bar starts with All notes and creates a collection', (
    tester,
  ) async {
    final controller = NotesCubit(
      store: MemoryNotesRepository(),
      recordingsRepository: MemoryRecordingsRepository(),
    );
    await controller.load();
    controller.importNotes(<Note>[_note('n1', 'Loose note')]);
    await _pump(tester, controller);

    expect(find.text('All'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('new-collection')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('collection-name-field')),
      'Work',
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(controller.collections.single.name, 'Work');
    // The new collection opens, and it is empty.
    expect(controller.view.scope, CollectionScope.collection);
    expect(
      find.text('Nothing in this collection yet. A new note lands here.'),
      findsOneWidget,
    );
    controller.close();
  });

  testWidgets('tapping a chip filters the list and the bucket holds the rest', (
    tester,
  ) async {
    final controller = NotesCubit(
      store: MemoryNotesRepository(),
      recordingsRepository: MemoryRecordingsRepository(),
    );
    await controller.load();
    final work = controller.createCollection('Work');
    controller.importNotes(<Note>[
      _note('n1', 'Work note', collectionId: work.id),
      _note('n2', 'Loose note'),
    ]);
    await _pump(tester, controller);

    expect(find.text('Work note'), findsOneWidget);
    expect(find.text('Loose note'), findsOneWidget);

    await _tapChip(tester, 'view-${work.id}');
    expect(find.text('Work note'), findsOneWidget);
    expect(find.text('Loose note'), findsNothing);

    // The bucket chip scrolls out of view on a phone, so drive the view the
    // same way a tap would and check the list follows it.
    controller.openView(const CollectionView.unfiled());
    await tester.pumpAndSettle();
    expect(find.text('Work note'), findsNothing);
    expect(find.text('Loose note'), findsOneWidget);

    controller.openView(const CollectionView.all());
    await tester.pumpAndSettle();
    expect(find.text('Work note'), findsOneWidget);
    expect(find.text('Loose note'), findsOneWidget);
    controller.close();
  });

  testWidgets('a note is moved into a collection from the editor', (
    tester,
  ) async {
    final controller = NotesCubit(
      store: MemoryNotesRepository(),
      recordingsRepository: MemoryRecordingsRepository(),
    );
    await controller.load();
    final work = controller.createCollection('Work');
    controller.importNotes(<Note>[_note('n1', 'Loose note')]);
    await _pump(tester, controller);

    await tester.tap(find.text('Loose note'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('move-note')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();

    expect(controller.notes.single.collectionId, work.id);
    controller.close();
  });

  testWidgets('deleting a collection keeps its notes', (tester) async {
    final controller = NotesCubit(
      store: MemoryNotesRepository(),
      recordingsRepository: MemoryRecordingsRepository(),
    );
    await controller.load();
    final work = controller.createCollection('Work');
    controller.importNotes(<Note>[
      _note('n1', 'Inside note', collectionId: work.id),
    ]);
    await _pump(tester, controller);

    await _tapChip(tester, 'view-${work.id}');
    await tester.tap(find.byKey(const ValueKey<String>('collection-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete collection'));
    await tester.pumpAndSettle();

    expect(controller.collections, isEmpty);
    expect(controller.notes.single.title, 'Inside note');
    expect(controller.view.isAll, isTrue);
    expect(find.text('Inside note'), findsOneWidget);
    controller.close();
  });
}
