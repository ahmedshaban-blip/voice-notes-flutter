import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart' show LocaleName;
import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/notes/presentation/screens/notes_page.dart';
import 'package:voicenotesflutter/features/backup/data/datasources/backup_service.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_service.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/theme/dark_theme.dart';
import 'package:voicenotesflutter/theme/light_theme.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

class FakeSpeech extends SpeechService {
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

/// Stands in for the system file dialogs: the packing and unpacking work is
/// covered in backup_audio_test.dart, this is about what the screen shows.
class FakeBackupService extends BackupService {
  const FakeBackupService({
    required super.recordings,
    this.onSave,
    this.onPick,
  });

  final Future<BackupResult> Function(
    NotesDocument document,
    List<Recording> recordings,
    void Function(BackupProgress progress) report,
  )?
  onSave;

  final Future<BackupRestore?> Function(
    void Function(BackupProgress progress) report,
  )?
  onPick;

  @override
  Future<BackupResult> save(
    NotesDocument document, {
    List<Recording> recordings = const <Recording>[],
    void Function(BackupProgress progress)? onProgress,
    BackupLabels labels = const BackupLabels(),
  }) {
    final save = onSave;
    if (save == null) {
      return super.save(
        document,
        recordings: recordings,
        onProgress: onProgress,
        labels: labels,
      );
    }
    return save(document, recordings, onProgress ?? (BackupProgress _) {});
  }

  @override
  Future<BackupRestore?> pickBackup({
    void Function(BackupProgress progress)? onProgress,
    BackupLabels labels = const BackupLabels(),
  }) {
    final pick = onPick;
    if (pick == null) {
      return super.pickBackup(onProgress: onProgress, labels: labels);
    }
    return pick(onProgress ?? (BackupProgress _) {});
  }
}

Future<NotesCubit> pumpPage(
  WidgetTester tester,
  BackupService backupService, {
  List<Note> seed = const <Note>[],
}) async {
  final controller = NotesCubit(
    store: MemoryNotesRepository(),
    recordingsRepository: MemoryRecordingsRepository(),
  );
  await controller.load();
  if (seed.isNotEmpty) {
    controller.importNotes(seed);
    await controller.flush();
  }
  await tester.pumpWidget(
    BlocProvider<NotesCubit>.value(
      value: controller,
      child: MaterialApp(
        theme: lightTheme(),
        darkTheme: darkTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NotesPage(
          controller: controller,
          backupService: backupService,
          speechService: FakeSpeech(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<void> openSettings(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('open-settings')));
  await tester.pumpAndSettle();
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

  testWidgets('a backup shows what it is doing, then what the file holds', (
    tester,
  ) async {
    final gate = Completer<void>();
    var recorded = 0;
    final service = FakeBackupService(
      recordings: MemoryRecordingsRepository(),
      onSave: (document, recordings, report) async {
        recorded = recordings.length;
        report(
          const BackupProgress(
            label: 'Packing voice clips',
            done: 1,
            total: 2,
            bytes: 1024,
          ),
        );
        await gate.future;
        return const BackupResult.saved(
          'voice-notes-2026-12-11.zip',
          clips: 2,
          bytes: 3 * 1024 * 1024,
        );
      },
    );
    final controller = await pumpPage(tester, service);
    addTearDown(controller.close);

    await openSettings(tester);
    await tester.tap(find.text('Back up to a file'));
    await tester.pump();
    await tester.pump();

    // While the clips are being packed the sheet says so, and it cannot be
    // dismissed out from under the work.
    expect(find.text('Backing up'), findsOneWidget);
    expect(find.text('Packing voice clips 1 of 2 · 1 KB'), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();

    expect(find.text('Backing up'), findsNothing);
    expect(
      find.textContaining(
        'Backup saved as voice-notes-2026-12-11.zip (3.0 MB)',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('2 voice clips'), findsOneWidget);
    // The clips on this phone were handed to the backup, not just the notes.
    expect(recorded, controller.recordings.length);
  });

  testWidgets('a clip left out of the backup is said out loud', (tester) async {
    final service = FakeBackupService(
      recordings: MemoryRecordingsRepository(),
      onSave: (document, recordings, report) async => const BackupResult.saved(
        'voice-notes-2026-12-11.zip',
        clips: 1,
        missingClips: 1,
        bytes: 2048,
      ),
    );
    final controller = await pumpPage(tester, service);
    addTearDown(controller.close);

    await openSettings(tester);
    await tester.tap(find.text('Back up to a file'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining(
        '1 clip was left out: their audio is not on this phone.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a restore brings the notes and the clips back', (tester) async {
    final note = Note(
      id: 'n1',
      title: 'With a clip',
      created: DateTime(2026, 12, 11, 8),
      updated: DateTime(2026, 12, 11, 8),
    );
    final clip = Recording(
      id: 'r1',
      noteId: 'n1',
      fileName: 'r1.m4a',
      durationMs: 4200,
      created: DateTime(2026, 12, 11, 8),
      source: RecordingSource.standalone,
    );
    final service = FakeBackupService(
      recordings: MemoryRecordingsRepository(),
      onPick: (report) async {
        report(
          const BackupProgress(
            label: 'Unpacking voice clips',
            done: 1,
            total: 1,
            bytes: 4096,
          ),
        );
        return BackupRestore(
          document: NotesDocument(notes: <Note>[note]),
          recordings: <Recording>[clip],
          audioFiles: 1,
        );
      },
    );
    final controller = await pumpPage(tester, service);
    addTearDown(controller.close);

    await openSettings(tester);
    await tester.tap(find.text('Restore from a file'));
    await tester.pumpAndSettle();

    expect(find.text('Restored 1 note and 1 voice clip'), findsOneWidget);
    expect(controller.notes.single.id, 'n1');
    expect(controller.latestRecordingFor('n1')?.fileName, 'r1.m4a');
  });

  testWidgets('an old JSON backup says it has no audio in it', (tester) async {
    final service = FakeBackupService(
      recordings: MemoryRecordingsRepository(),
      onPick: (report) async => BackupRestore(
        document: NotesDocument(
          notes: <Note>[
            Note(
              id: 'n1',
              title: 'Old note',
              created: DateTime(2026, 12, 9, 8),
              updated: DateTime(2026, 12, 9, 8),
            ),
          ],
        ),
        legacy: true,
      ),
    );
    final controller = await pumpPage(tester, service);
    addTearDown(controller.close);

    await openSettings(tester);
    await tester.tap(find.text('Restore from a file'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('made before audio was kept in it'),
      findsOneWidget,
    );
    expect(controller.notes.single.id, 'n1');
    expect(controller.recordings, isEmpty);
  });

  testWidgets('a file that is not a backup is refused calmly', (tester) async {
    final service = FakeBackupService(
      recordings: MemoryRecordingsRepository(),
      onPick: (report) async =>
          throw const FormatException('Not a notes backup'),
    );
    final controller = await pumpPage(tester, service);
    addTearDown(controller.close);

    await openSettings(tester);
    await tester.tap(find.text('Restore from a file'));
    await tester.pumpAndSettle();

    expect(find.text('That file is not a notes backup'), findsOneWidget);
  });
}
