import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' show LocaleName;
import 'package:voicenotesflutter/app/app.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_service.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

class FakeSpeechService extends SpeechService {
  @override
  Future<bool> ensureReady() async => true;

  @override
  Future<List<LocaleName>> availableLocales() async => const <LocaleName>[];

  @override
  Future<bool> startListening({
    required String localeId,
    required void Function(SpeechRecognitionResult result) onResult,
    required void Function(SpeechProblem problem) onProblem,
    void Function(double level)? onLevel,
    void Function(String status)? onStatus,
  }) async {
    return false;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}
}

Note note(String id, String title, String body, {bool pinned = false}) => Note(
      id: id,
      title: title,
      body: body,
      pinned: pinned,
      created: DateTime(2026, 12, 1, 10),
      updated: DateTime(2026, 12, 6, 18, 20),
    );

Future<NotesCubit> pumpApp(
  WidgetTester tester, {
  List<Note> seed = const <Note>[],
}) async {
  final controller = NotesCubit(store: MemoryNotesRepository(), recordingsRepository: MemoryRecordingsRepository());
  await controller.load();
  if (seed.isNotEmpty) {
    controller.importNotes(seed);
    await controller.flush();
  }
  await tester.pumpWidget(
    VoiceNotesApp(controller: controller, speechService: FakeSpeechService()),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.implicitView!.physicalSize = const Size(1080, 2340);
    binding.platformDispatcher.implicitView!.devicePixelRatio = 2.625;
  });

  testWidgets('empty state offers a new note', (tester) async {
    await pumpApp(tester);
    expect(find.text('No notes yet'), findsOneWidget);
    expect(find.text('New note'), findsOneWidget);
  });

  testWidgets('settings sheet updates immediately when the theme changes', (tester) async {
    final controller = await pumpApp(tester);
    addTearDown(controller.close);

    await tester.tap(find.byKey(const ValueKey<String>('open-settings')));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Settings')).style!.color,
      AppColors.light.ink,
    );

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(controller.themeMode, ThemeMode.dark);
    expect(
      tester.widget<Text>(find.text('Settings')).style!.color,
      AppColors.dark.ink,
    );
  });

  testWidgets('creates a note, types in it, and lists it', (tester) async {
    final controller = await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey<String>('new-note')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('note-title')),
      'اجتماع بكرة',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('note-body')),
      'أكلم محمد الساعة عشرة',
    );
    await tester.pumpAndSettle();

    expect(controller.notes.single.title, 'اجتماع بكرة');
    expect(controller.notes.single.body, 'أكلم محمد الساعة عشرة');

    await tester.tap(find.byTooltip('All notes'));
    await tester.pumpAndSettle();
    expect(find.text('اجتماع بكرة'), findsOneWidget);
  });

  testWidgets('search ignores diacritics and alef variants', (tester) async {
    await pumpApp(
      tester,
      seed: <Note>[
        note('1', 'قائمة', 'أحمد اتصل'),
        note('2', 'شغل', 'تقرير الأسبوع'),
        note('3', 'Shopping', 'milk and bread'),
      ],
    );

    await tester.enterText(
      find.byKey(const ValueKey<String>('search-field')),
      'احمد',
    );
    await tester.pumpAndSettle();

    expect(find.text('قائمة'), findsOneWidget);
    expect(find.text('شغل'), findsNothing);
    expect(find.text('Shopping'), findsNothing);
  });

  testWidgets('pinning a note moves it into the pinned section', (tester) async {
    final controller = await pumpApp(
      tester,
      seed: <Note>[
        note('1', 'قائمة', 'أحمد اتصل'),
        note('2', 'شغل', 'تقرير الأسبوع'),
      ],
    );

    await tester.tap(find.text('شغل'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('pin-note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('All notes'));
    await tester.pumpAndSettle();

    expect(controller.notes.firstWhere((n) => n.id == '2').pinned, isTrue);
    // The pinned note gets its own heading; the rest of the list is grouped by
    // when each note was last written, so no fixed label follows it here.
    expect(find.text('Pinned'), findsOneWidget);
    expect(find.text('قائمة'), findsOneWidget);
  });

  testWidgets('delete asks first, then removes the note', (tester) async {
    final controller = await pumpApp(
      tester,
      seed: <Note>[note('1', 'قائمة', 'أحمد اتصل')],
    );

    await tester.tap(find.text('قائمة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('delete-note')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Delete'), findsWidgets);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(controller.notes, isEmpty);
    expect(find.text('No notes yet'), findsOneWidget);
  });

  testWidgets('wide layout shows list and editor together', (tester) async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.implicitView!.physicalSize = const Size(2400, 1600);
    binding.platformDispatcher.implicitView!.devicePixelRatio = 2;

    await pumpApp(tester, seed: <Note>[note('1', 'قائمة', 'أحمد اتصل')]);

    expect(find.byKey(const ValueKey<String>('search-field')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('note-body')), findsOneWidget);
  });
}
