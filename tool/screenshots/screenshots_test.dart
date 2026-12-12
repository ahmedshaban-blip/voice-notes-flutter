import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' show LocaleName;
import 'package:voicenotesflutter/app/app.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/audio_service.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_service.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

/// Renders the app to PNGs so the layout can be reviewed without a device.
/// Lives outside test/ so `flutter test` does not run it.
///   flutter test tool/screenshots/screenshots_test.dart --update-goldens
class _FakeSpeech extends SpeechService {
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
  }) async => false;

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}
}

/// No audio plugin in a screenshot run: the panel draws its rows from the
/// stored lengths, and nothing is played.
class _SilentPlayer extends AudioPlayerService {
  @override
  Future<PlaybackResult> load(String path, {void Function()? onChange}) async {
    onChange?.call();
    return const PlaybackResult.ready();
  }

  @override
  Future<String?> play({
    Duration confirmWindow = const Duration(milliseconds: 2500),
  }) async => null;

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

Future<void> _loadFonts() async {
  final plex = FontLoader('IBMPlexArabic');
  for (final weight in <String>['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes = File('assets/fonts/IBMPlexSansArabic-$weight.ttf')
        .readAsBytesSync();
    plex.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  }
  await plex.load();

  // The mono face carries the micro labels, the counts and the language codes;
  // without it those lines render as empty boxes.
  final mono = FontLoader('JetBrainsMono');
  for (final weight in <String>['Medium', 'Bold']) {
    final bytes = File('assets/fonts/JetBrainsMono-$weight.ttf')
        .readAsBytesSync();
    mono.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  }
  await mono.load();

  // The system sheet's heading face. No Arabic in it, so Arabic headings fall
  // back to Plex above, exactly as they do on the phone.
  final headings = FontLoader('SpaceGrotesk');
  for (final weight in <String>['Medium', 'SemiBold', 'Bold']) {
    final bytes = File('assets/fonts/SpaceGrotesk-$weight.ttf')
        .readAsBytesSync();
    headings.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  }
  await headings.load();

  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    final icons = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons');
      loader.addFont(
        Future<ByteData>.value(ByteData.sublistView(icons.readAsBytesSync())),
      );
      await loader.load();
    }
  }
}

List<Collection> _collections() => <Collection>[
  Collection(id: 'c1', name: 'شغل', created: DateTime(2026, 11, 20)),
  Collection(id: 'c2', name: 'Personal', created: DateTime(2026, 11, 22)),
];

List<Note> _seed({bool grouped = false}) {
  final base = DateTime(2026, 12, 7, 9);
  String? inCollection(String id) => grouped ? id : null;
  return <Note>[
    Note(
      id: 'a',
      collectionId: inCollection('c1'),
      title: 'اجتماع فريق الموبايل',
      body:
          'أكلم محمد عن الـ release بكرة الصبح. '
          'محتاجين نراجع الـ performance قبل ما نرفع النسخة على الـ store.',
      pinned: true,
      created: base.subtract(const Duration(days: 1)),
      updated: base,
    ),
    Note(
      id: 'b',
      collectionId: inCollection('c2'),
      title: 'Shopping list',
      body: 'milk, bread, olive oil, coffee beans\nولازم أجيب شاحن جديد',
      created: base.subtract(const Duration(days: 2)),
      updated: base.subtract(const Duration(hours: 3)),
    ),
    Note(
      id: 'c',
      collectionId: inCollection('c2'),
      title: 'أفكار للسيرة الذاتية',
      body:
          'أضيف مشروع Flutter الأخير، وأكتب عن الـ CI/CD pipeline اللي عملته.',
      created: base.subtract(const Duration(days: 4)),
      updated: base.subtract(const Duration(days: 1)),
    ),
    Note(
      id: 'd',
      collectionId: inCollection('c1'),
      title: 'Interview notes',
      body:
          'They asked about state management, testing and how I handle '
          'offline-first data. Follow up on Thursday.',
      created: base.subtract(const Duration(days: 6)),
      updated: base.subtract(const Duration(days: 2)),
    ),
    Note(
      id: 'e',
      title: 'فاتورة النت',
      body: 'متأخرة، أدفعها قبل يوم ١٢.',
      created: base.subtract(const Duration(days: 8)),
      updated: base.subtract(const Duration(days: 5)),
    ),
  ];
}

/// Notes stamped relative to today, so the list's date headings are the ones a
/// person sees on a real phone: today, yesterday, this week, this month. The
/// clock times are pinned so a golden does not change with the hour.
List<Note> _seedRecent() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime daysAgo(int days, {int hour = 10}) =>
      today.subtract(Duration(days: days)).add(Duration(hours: hour));
  return <Note>[
    Note(
      id: 'a',
      collectionId: 'c1',
      title: 'اجتماع فريق الموبايل',
      body:
          'أكلم محمد عن الـ release بكرة الصبح. '
          'محتاجين نراجع الـ performance قبل ما نرفع النسخة على الـ store.',
      created: daysAgo(2),
      updated: daysAgo(0, hour: 9),
    ),
    Note(
      id: 'b',
      collectionId: 'c2',
      title: 'Shopping list',
      body: 'milk, bread, olive oil, coffee beans\nولازم أجيب شاحن جديد',
      created: daysAgo(3),
      updated: daysAgo(1, hour: 20),
    ),
    Note(
      id: 'c',
      collectionId: 'c2',
      title: 'أفكار للسيرة الذاتية',
      body:
          'أضيف مشروع Flutter الأخير، وأكتب عن الـ CI/CD pipeline اللي عملته.',
      created: daysAgo(9),
      updated: daysAgo(3, hour: 18),
    ),
    Note(
      id: 'd',
      title: 'Interview notes',
      body:
          'They asked about state management, testing and how I handle '
          'offline-first data. Follow up on Thursday.',
      created: daysAgo(20),
      updated: daysAgo(12, hour: 11),
    ),
  ];
}

Future<NotesCubit> _pump(
  WidgetTester tester, {
  Size size = const Size(411, 891),
  List<Note> seed = const <Note>[],
  List<Collection> collections = const <Collection>[],
  String? selectedId,
  String? openCollectionId,
  List<Recording> recordings = const <Recording>[],
  bool dark = false,
  String? language,
  double bottomInset = 0,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  if (bottomInset > 0) {
    // Pretend the phone has a system navigation bar (gesture pill or three
    // buttons) occupying the bottom of the screen.
    tester.view.padding = FakeViewPadding(bottom: bottomInset * 3);
    tester.view.viewPadding = FakeViewPadding(bottom: bottomInset * 3);
  }
  addTearDown(tester.view.reset);

  final controller = NotesCubit(
    store: MemoryNotesRepository(),
    recordingsRepository: MemoryRecordingsRepository(),
  );
  await controller.load();
  if (seed.isNotEmpty || collections.isNotEmpty) {
    controller.importDocument(
      NotesDocument(notes: seed, collections: collections),
    );
  }
  for (final recording in recordings) {
    await controller.addRecording(recording);
  }
  if (openCollectionId != null) {
    controller.openView(CollectionView.collection(openCollectionId));
  }
  if (dark) controller.setThemeMode(ThemeMode.dark);
  if (language != null) controller.setUiLanguage(language);
  if (selectedId != null) controller.select(selectedId);
  await controller.flush();

  await tester.pumpWidget(
    VoiceNotesApp(
      controller: controller,
      speechService: _FakeSpeech(),
      player: _SilentPlayer(),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('phone list', (tester) async {
    await _pump(tester, seed: _seed());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_list_light.png'),
    );
  });

  testWidgets('phone list with collections', (tester) async {
    await _pump(
      tester,
      seed: _seed(grouped: true),
      collections: _collections(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_collections_light.png'),
    );
  });

  testWidgets('phone open collection', (tester) async {
    await _pump(
      tester,
      seed: _seed(grouped: true),
      collections: _collections(),
      openCollectionId: 'c1',
      dark: true,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_collection_dark.png'),
    );
  });

  testWidgets('phone editor', (tester) async {
    await _pump(tester, seed: _seed(), selectedId: 'a');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_editor_light.png'),
    );
  });

  testWidgets('phone editor with recordings', (tester) async {
    await _pump(
      tester,
      seed: _seed(),
      selectedId: 'a',
      recordings: <Recording>[
        Recording(
          id: 'r1',
          noteId: 'a',
          fileName: 'r1.m4a',
          durationMs: 7400,
          created: DateTime(2026, 12, 7, 20, 14),
          source: RecordingSource.standalone,
        ),
        Recording(
          id: 'r2',
          noteId: 'a',
          fileName: 'r2.m4a',
          durationMs: 15400,
          created: DateTime(2026, 12, 7, 21, 3),
        ),
      ],
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_editor_recordings_light.png'),
    );
  });

  testWidgets('move to collection sheet', (tester) async {
    await _pump(
      tester,
      seed: _seed(grouped: true),
      collections: _collections(),
      selectedId: 'a',
    );
    await tester.tap(find.byKey(const ValueKey<String>('move-note')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_move_sheet_light.png'),
    );
  });

  testWidgets('phone editor dark', (tester) async {
    await _pump(tester, seed: _seed(), selectedId: 'b', dark: true);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_editor_dark.png'),
    );
  });

  testWidgets('phone empty state', (tester) async {
    await _pump(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_empty_light.png'),
    );
  });

  testWidgets('phone settings sheet', (tester) async {
    await _pump(tester, seed: _seed());
    await tester.tap(find.byKey(const ValueKey<String>('open-settings')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_settings_light.png'),
    );
  });

  testWidgets('settings sheet clears the navigation bar', (tester) async {
    await _pump(tester, seed: _seed(), bottomInset: 34);
    await tester.tap(find.byKey(const ValueKey<String>('open-settings')));
    await tester.pumpAndSettle();
    // Scroll to the very end of the sheet, where the footer lives.
    for (var i = 0; i < 3; i++) {
      await tester.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_settings_navbar.png'),
    );
  });

  testWidgets('move sheet clears the navigation bar', (tester) async {
    await _pump(
      tester,
      seed: _seed(grouped: true),
      collections: _collections(),
      selectedId: 'a',
      bottomInset: 34,
    );
    await tester.tap(find.byKey(const ValueKey<String>('move-note')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_move_sheet_navbar.png'),
    );
  });

  testWidgets('language sheet clears the navigation bar', (tester) async {
    await _pump(tester, seed: _seed(), selectedId: 'a', bottomInset: 34);
    await tester.tap(find.text('AR-EG'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_language_sheet_navbar.png'),
    );
  });

  testWidgets('wide layout', (tester) async {
    await _pump(
      tester,
      size: const Size(1180, 820),
      seed: _seed(),
      selectedId: 'a',
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/wide_light.png'),
    );
  });

  testWidgets('phone list arabic', (tester) async {
    await _pump(tester, seed: _seed(), language: 'ar');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_list_ar_light.png'),
    );
  });

  testWidgets('phone editor arabic dark', (tester) async {
    await _pump(
      tester,
      seed: _seed(),
      selectedId: 'a',
      dark: true,
      language: 'ar',
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_editor_ar_dark.png'),
    );
  });

  testWidgets('phone settings arabic', (tester) async {
    await _pump(tester, seed: _seed(), language: 'ar');
    await tester.tap(find.byKey(const ValueKey<String>('open-settings')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_settings_ar_light.png'),
    );
  });

  testWidgets('phone list recent light', (tester) async {
    await _pump(tester, seed: _seedRecent(), collections: _collections());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_list_recent_light.png'),
    );
  });

  testWidgets('phone list recent dark', (tester) async {
    await _pump(
      tester,
      seed: _seedRecent(),
      collections: _collections(),
      dark: true,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_list_recent_dark.png'),
    );
  });

  testWidgets('phone list recent arabic light', (tester) async {
    await _pump(
      tester,
      seed: _seedRecent(),
      collections: _collections(),
      language: 'ar',
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_list_recent_ar_light.png'),
    );
  });

  testWidgets('phone list recent arabic dark', (tester) async {
    await _pump(
      tester,
      seed: _seedRecent(),
      collections: _collections(),
      dark: true,
      language: 'ar',
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_list_recent_ar_dark.png'),
    );
  });
}
