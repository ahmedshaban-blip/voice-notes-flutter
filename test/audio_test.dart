import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart' show LocaleName;
import 'package:voicenotesflutter/app/app.dart';
import 'package:voicenotesflutter/features/recordings/domain/repositories/recordings_repository.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/audio_service.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/clip_transcriber.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_service.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';
import 'package:voicenotesflutter/features/backup/data/models/backup_decode.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

class FakeRecorder extends AudioRecorderService {
  FakeRecorder({this.accepts = true});

  final bool accepts;
  int starts = 0;
  int stops = 0;
  bool cancelled = false;

  /// Whether the recorder is really capturing, as the plugin would answer.
  bool running = false;

  /// Start answers yes but nothing is captured.
  bool silentStart = false;

  /// What the row shows as the running time. The editor reads it from the
  /// ticker, so a test can move it and pump.
  Duration fakeElapsed = Duration.zero;

  /// When set, the permission answer waits for it: that is the microphone
  /// prompt on a phone that has never granted it.
  Completer<bool>? permission;

  @override
  Future<bool> hasPermission() async {
    final pending = permission;
    if (pending != null) return pending.future;
    return accepts;
  }

  @override
  Future<bool> start(String path) async {
    starts++;
    running = accepts && !silentStart;
    return accepts;
  }

  @override
  Future<bool> isRunning() async => running;

  @override
  Duration get elapsed => fakeElapsed;

  @override
  Future<int> stop() async {
    stops++;
    running = false;
    fakeElapsed = Duration.zero;
    return accepts ? 4200 : 0;
  }

  @override
  Future<void> cancel() async {
    cancelled = true;
    running = false;
  }

  @override
  Future<void> dispose() async {}
}

class FakePlayer extends AudioPlayerService {
  String? loaded;
  PlaybackResult loadResult = const PlaybackResult.ready();
  String? playProblem;
  int plays = 0;

  @override
  Future<PlaybackResult> load(String path, {void Function()? onChange}) async {
    loaded = path;
    // Real playback would fill this in; the panel falls back to the length
    // stored with the recording until it does.
    total = Duration.zero;
    onChange?.call();
    return loadResult;
  }

  @override
  Future<String?> play({
    Duration confirmWindow = const Duration(milliseconds: 2500),
  }) async {
    plays++;
    if (loaded == null) {
      return 'Nothing is loaded in the player for this recording.';
    }
    playing = !playing;
    return playProblem;
  }

  @override
  bool get hasSource => loaded != null;

  @override
  Future<void> rewind() async {
    playing = false;
    position = Duration.zero;
  }

  @override
  Future<void> stop() async {
    playing = false;
    position = Duration.zero;
  }

  @override
  Future<void> dispose() async {}
}

/// A phone whose recogniser answers on demand, so a test can decide what a
/// transcribe of a saved recording hears and when.
class ScriptedTranscriber extends ClipTranscriber {
  ScriptedTranscriber({this.available = true, this.reason})
    : super(speech: SpeechService(), player: AudioPlayerService());

  final bool available;
  final String? reason;

  /// Every file the editor asked about, in order.
  final List<String> asked = <String>[];
  int calls = 0;

  /// When set, a call waits for it instead of answering straight away.
  Completer<ClipTranscriptionResult>? pending;

  /// What the recogniser is supposed to have heard.
  String words = 'words heard from the speaker';

  /// When set, the answer is a failure carrying this reason.
  String? failure;

  @override
  Future<TranscribeSupport> support() async => available
      ? const TranscribeSupport.supported()
      : TranscribeSupport.unavailable(reason ?? 'noRecognizer');

  @override
  Future<ClipTranscriptionResult> transcribe({
    required String path,
    required Duration expected,
    required void Function(String words) onWords,
    required String localeId,
    void Function(String status)? onStatus,
    bool Function()? cancelled,
  }) async {
    calls++;
    asked.add(path);
    final waiting = pending;
    if (waiting != null) return waiting.future;
    final why = failure;
    if (why != null) {
      return ClipTranscriptionResult.failed(
        why,
        facts: 'played 0.0 s in 1 part',
      );
    }
    onWords(words);
    return const ClipTranscriptionResult.ok();
  }

  @override
  Future<void> cancel() async {}
}

/// A repository whose audio files have gone missing from the phone.
class LossyRecordings extends MemoryRecordingsRepository {
  @override
  Future<String?> fileProblem(
    String fileName, {
    FileProblemText text = const FileProblemText(),
  }) async => text.missing;
}

class ScriptedSpeech extends SpeechService {
  void Function(String words, bool isFinal)? _onResult;
  void Function(String status)? _onStatus;
  void Function(SpeechProblem problem)? _onProblem;
  int starts = 0;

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
  }) async {
    starts++;
    _onResult = onResult;
    _onStatus = onStatus;
    _onProblem = onProblem;
    onStatus?.call('listening');
    return true;
  }

  /// The recogniser gives up, exactly as the service reported it on his phone.
  void fail(SpeechProblem problem) => _onProblem?.call(problem);

  void say(String words, {bool finalResult = true}) =>
      _onResult?.call(words, finalResult);

  void end() => _onStatus?.call('done');

  /// The recogniser ends its own session after a pause, exactly as the plugin
  /// reports it before the app decides what to do next.
  void endedByPhone() => _onStatus?.call('notListening');

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}
}

Note note(String id, String title, {String body = ''}) => Note(
  id: id,
  title: title,
  body: body,
  created: DateTime(2026, 12, 7, 9),
  updated: DateTime(2026, 12, 7, 9),
);

void main() {
  group('recordings index', () {
    test('round trip keeps every field', () {
      final recording = Recording(
        id: 'r1',
        noteId: 'n1',
        fileName: 'r1.m4a',
        durationMs: 4200,
        created: DateTime(2026, 12, 7, 20),
      );
      final again = RecordingsIndex.decode(
        RecordingsIndex(recordings: <Recording>[recording]).encode(),
      );
      expect(again.recordings.single, recording);
    });

    test('the source of a recording survives the round trip', () {
      final clip = Recording(
        id: 'r2',
        noteId: 'n1',
        fileName: 'r2.m4a',
        durationMs: 9000,
        created: DateTime(2026, 12, 8, 7),
        source: RecordingSource.standalone,
      );
      final again = RecordingsIndex.decode(
        RecordingsIndex(recordings: <Recording>[clip]).encode(),
      );
      expect(again.recordings.single.source, RecordingSource.standalone);
      expect(again.recordings.single.isStandalone, isTrue);
    });

    test('an index written before the source field reads as dictation', () {
      final old = RecordingsIndex.decode(
        '{"version":1,"recordings":[{"id":"r1","noteId":"n1","file":"r1.m4a","ms":4000,"created":0}]}',
      );
      expect(old.recordings.single.source, RecordingSource.dictation);
      expect(old.recordings.single.isStandalone, isFalse);
    });

    test('a broken or empty index is not fatal', () {
      expect(RecordingsIndex.decode('{}').recordings, isEmpty);
      expect(RecordingsIndex.decode('{"recordings": 5}').recordings, isEmpty);
      expect(
        RecordingsIndex.decode('{"recordings": [{"id": "r1"}]}').recordings,
        isEmpty,
      );
    });
  });

  group('controller', () {
    late MemoryNotesRepository store;
    late MemoryRecordingsRepository audio;
    late NotesCubit controller;

    setUp(() async {
      store = MemoryNotesRepository();
      audio = MemoryRecordingsRepository();
      controller = NotesCubit(store: store, recordingsRepository: audio);
      await controller.load();
    });

    tearDown(() => controller.close());

    Recording recording(String id, String noteId, {int ms = 4000}) => Recording(
      id: id,
      noteId: noteId,
      fileName: '$id.m4a',
      durationMs: ms,
      created: DateTime(2026, 12, 7, 20),
    );

    test('adds a recording and keeps it in the index', () async {
      final a = controller.createNote();
      await controller.addRecording(recording('r1', a.id));
      expect(controller.latestRecordingFor(a.id)?.id, 'r1');
      expect(audio.index.recordings.single.id, 'r1');
    });

    test('the newest recording wins', () async {
      final a = controller.createNote();
      await controller.addRecording(recording('r1', a.id));
      await controller.addRecording(
        Recording(
          id: 'r2',
          noteId: a.id,
          fileName: 'r2.m4a',
          durationMs: 9000,
          created: DateTime(2026, 12, 7, 21),
        ),
      );
      expect(controller.latestRecordingFor(a.id)?.id, 'r2');
      expect(controller.recordingsFor(a.id).length, 2);
    });

    test('deleting a note deletes its audio too', () async {
      final a = controller.createNote();
      final b = controller.createNote();
      await controller.addRecording(recording('r1', a.id));
      await controller.addRecording(recording('r2', b.id));
      await controller.flush();

      controller.deleteNote(a.id);
      await Future<void>.delayed(Duration.zero);

      expect(controller.recordings.map((r) => r.id), <String>['r2']);
      expect(controller.latestRecordingFor(b.id)?.id, 'r2');
    });

    test('deleting one recording keeps the note and the others', () async {
      final a = controller.createNote();
      controller.editNote(a.id, title: 'Keep me', body: 'text');
      await controller.addRecording(recording('r1', a.id));
      await controller.addRecording(
        Recording(
          id: 'r2',
          noteId: a.id,
          fileName: 'r2.m4a',
          durationMs: 1000,
          created: DateTime(2026, 12, 7, 21),
        ),
      );

      await controller.removeRecording('r2');

      expect(controller.recordings.map((r) => r.id), <String>['r1']);
      expect(controller.notes.single.title, 'Keep me');
    });

    test(
      'a reload drops audio whose note is gone, and keeps the rest',
      () async {
        final a = controller.createNote();
        await controller.addRecording(recording('r1', a.id));
        await controller.flush();
        expect(audio.index.recordings.length, 1);

        // The note disappears from the notes file behind the app's back.
        final fresh = NotesCubit(
          store: MemoryNotesRepository(),
          recordingsRepository: audio,
        );
        await fresh.load();
        expect(fresh.recordings, isEmpty);
        expect(audio.index.recordings, isEmpty);
        fresh.close();
      },
    );

    test('a note survives a missing audio file', () async {
      final a = controller.createNote();
      controller.editNote(a.id, title: 'Still here');
      await controller.addRecording(recording('r1', a.id));
      await controller.flush();

      final fresh = NotesCubit(
        store: store,
        recordingsRepository: MemoryRecordingsRepository(),
      );
      await fresh.load();
      expect(fresh.notes.single.title, 'Still here');
      expect(fresh.latestRecordingFor(a.id), isNull);
      fresh.close();
    });
  });

  group('backup', () {
    test('the JSON backup carries notes and collections, not audio', () {
      final document = NotesCubit(
        store: MemoryNotesRepository(),
        recordingsRepository: MemoryRecordingsRepository(),
      ).document;
      final encoded = document.toJson().toString();
      expect(encoded.contains('m4a'), isFalse);
      expect(encoded.contains('recordings'), isFalse);
      // The decoder reads a backup back without inventing audio.
      final restored = decodeBackup(
        '{"version":2,"notes":[],"collections":[]}',
      );
      expect(restored.notes, isEmpty);
    });
  });

  group('editor', () {
    Future<NotesCubit> openNote(
      WidgetTester tester, {
      required List<Recording> recordings,
      FakePlayer? player,
      FakeRecorder? recorder,
      ScriptedSpeech? speech,
      ScriptedTranscriber? transcriber,
      MemoryRecordingsRepository? repository,
      String body = '',
    }) async {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      binding.platformDispatcher.implicitView!.physicalSize = const Size(
        1080,
        2340,
      );
      binding.platformDispatcher.implicitView!.devicePixelRatio = 2.625;

      final controller = NotesCubit(
        store: MemoryNotesRepository(),
        recordingsRepository: repository ?? MemoryRecordingsRepository(),
      );
      await controller.load();
      final note = controller.createNote();
      controller.editNote(note.id, title: 'With audio', body: body);
      for (final recording in recordings) {
        // The seeds carry a placeholder note id; they belong to this note.
        await controller.addRecording(
          Recording(
            id: recording.id,
            noteId: note.id,
            fileName: recording.fileName,
            durationMs: recording.durationMs,
            created: recording.created,
            source: recording.source,
          ),
        );
      }
      controller.select(note.id);

      await tester.pumpWidget(
        VoiceNotesApp(
          controller: controller,
          speechService: speech ?? ScriptedSpeech(),
          recorder: recorder ?? FakeRecorder(),
          player: player ?? FakePlayer(),
          transcriber: transcriber ?? ScriptedTranscriber(),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    Recording clip(
      String id,
      String noteId, {
      int ms = 4000,
      DateTime? at,
      RecordingSource? source,
    }) => Recording(
      id: id,
      noteId: noteId,
      fileName: '$id.m4a',
      durationMs: ms,
      created: at ?? DateTime(2026, 12, 8, 7),
      source: source ?? RecordingSource.standalone,
    );

    testWidgets('every recording gets its own row and the row plays its file', (
      tester,
    ) async {
      final player = FakePlayer();
      final controller = await openNote(
        tester,
        recordings: <Recording>[
          clip('r1', 'seed', at: DateTime(2026, 12, 7, 20)),
        ],
        player: player,
      );
      final noteId = controller.notes.single.id;
      await controller.addRecording(clip('r2', noteId, ms: 9000));
      await tester.pumpAndSettle();

      expect(find.byKey(ValueKey<String>('clip-play-r1')), findsOneWidget);
      expect(find.byKey(ValueKey<String>('clip-play-r2')), findsOneWidget);
      // Newest first, and its length is known before anything is played.
      expect(find.text('0:09'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('clip-play-r1')));
      await tester.pumpAndSettle();
      expect(player.loaded, contains('r1.m4a'));
      expect(player.plays, 1);
      controller.close();
    });

    testWidgets('the record button keeps a voice clip in the note', (
      tester,
    ) async {
      final recorder = FakeRecorder();
      final controller = await openNote(
        tester,
        recordings: const <Recording>[],
        recorder: recorder,
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-record')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(recorder.starts, 1);
      // The button turns into Stop with a running clock.
      expect(find.text('Stop'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('clip-record')));
      await tester.pumpAndSettle();

      expect(recorder.stops, 1);
      expect(controller.recordings.length, 1);
      expect(controller.recordings.single.source, RecordingSource.standalone);
      expect(controller.recordings.single.durationMs, 4200);
      expect(
        find.byKey(
          ValueKey<String>('clip-play-${controller.recordings.single.id}'),
        ),
        findsOneWidget,
      );
      controller.close();
    });

    testWidgets('dictation writes the words and keeps no audio', (
      tester,
    ) async {
      final recorder = FakeRecorder();
      final speech = ScriptedSpeech();
      final controller = await openNote(
        tester,
        recordings: const <Recording>[],
        recorder: recorder,
        speech: speech,
      );

      await tester.tap(find.byKey(const ValueKey<String>('dictate')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // The recogniser runs on its own: the recorder never opens, so a
      // dictation cannot leave a voice clip behind it.
      expect(speech.starts, 1);
      expect(recorder.starts, 0);

      speech.say('أكلم محمد بكرة');
      await tester.pumpAndSettle();
      expect(controller.notes.single.body, contains('أكلم محمد بكرة'));

      await tester.tap(find.byKey(const ValueKey<String>('dictate')));
      await tester.pumpAndSettle();

      // Nothing was recorded, nothing was saved, and the note holds words only.
      expect(recorder.starts, 0);
      expect(recorder.stops, 0);
      expect(controller.recordings, isEmpty);
      expect(find.textContaining('Dictation audio'), findsNothing);
      expect(find.textContaining('Voice clip'), findsNothing);
      controller.close();
    });

    testWidgets('a record tap survives the microphone prompt', (tester) async {
      final recorder = FakeRecorder()..permission = Completer<bool>();
      final controller = await openNote(
        tester,
        recordings: const <Recording>[],
        recorder: recorder,
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-record')));
      await tester.pump();

      // The prompt takes the window focus away, which is `inactive`, not a
      // pause. Ending the take there is what reset the counter to zero the
      // instant he granted the microphone.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();

      recorder.permission!.complete(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      // Still recording, with the recorder really running.
      expect(recorder.starts, 1);
      expect(recorder.running, isTrue);
      expect(find.text('Stop'), findsOneWidget);

      recorder.fakeElapsed = const Duration(seconds: 3);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.textContaining('0:03'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('clip-record')));
      await tester.pumpAndSettle();
      expect(recorder.stops, 1);
      expect(controller.recordings.length, 1);
      expect(controller.recordings.single.durationMs, 4200);
      controller.close();
    });

    testWidgets('a recorder that opens but never captures says so', (
      tester,
    ) async {
      final recorder = FakeRecorder()..silentStart = true;
      final controller = await openNote(
        tester,
        recordings: const <Recording>[],
        recorder: recorder,
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-record')));
      await tester.pumpAndSettle();

      // No counter over nothing: the take is thrown away and the row says why.
      expect(recorder.cancelled, isTrue);
      expect(controller.recordings, isEmpty);
      expect(find.textContaining('is not capturing'), findsOneWidget);
      controller.close();
    });

    testWidgets('a recording the phone ends says why and keeps what it got', (
      tester,
    ) async {
      final recorder = FakeRecorder();
      final controller = await openNote(
        tester,
        recordings: const <Recording>[],
        recorder: recorder,
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-record')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Stop'), findsOneWidget);

      recorder.onStopped?.call(
        'the phone ended the recording: the microphone was taken',
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('microphone was taken'), findsWidgets);
      expect(controller.recordings.length, 1);
      controller.close();
    });

    testWidgets('a recording that captured nothing leaves no row', (
      tester,
    ) async {
      final controller = await openNote(
        tester,
        recordings: const <Recording>[],
        recorder: FakeRecorder(accepts: false),
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-record')));
      await tester.pumpAndSettle();

      // No microphone permission: nothing is saved and the note says why.
      expect(controller.recordings, isEmpty);
      expect(
        find.textContaining('Microphone permission is off'),
        findsOneWidget,
      );
      controller.close();
    });

    testWidgets('transcribe plays the clip and keeps the words', (
      tester,
    ) async {
      final player = FakePlayer();
      final transcriber = ScriptedTranscriber()
        ..words = 'words heard from the speaker';
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed', ms: 400)],
        player: player,
        transcriber: transcriber,
        body: 'keep this',
      );
      final noteId = controller.notes.single.id;
      await controller.addRecording(clip('r2', noteId, ms: 400));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('clip-transcribe-r2')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // The clip the row belongs to is the one that is played out loud.
      expect(transcriber.calls, 1);
      expect(transcriber.asked.single, endsWith('r2.m4a'));

      await tester.pumpAndSettle();

      // The row and the status line say the words came from the recording.
      expect(
        find.textContaining('Transcribed from the recording'),
        findsWidgets,
      );

      final body = controller.notes.single.body;
      expect(body, contains('keep this'));
      expect(body, contains('words heard from the speaker'));
      // The audio stayed exactly where it was.
      expect(controller.recordings.map((r) => r.id), contains('r2'));
      expect(find.text('Working…'), findsNothing);
      controller.close();
    });

    testWidgets('a transcribe that hears nothing says why on the row', (
      tester,
    ) async {
      final transcriber = ScriptedTranscriber()
        ..failure =
            'The phone played the clip but the recogniser heard no words';
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed', ms: 400)],
        transcriber: transcriber,
        body: 'keep this',
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('clip-transcribe-r1')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      // The reason goes on the row, nothing is left working, and the audio and
      // the note are untouched.
      expect(transcriber.calls, 1);
      expect(find.textContaining('heard no words'), findsWidgets);
      expect(find.textContaining('Nothing was transcribed'), findsOneWidget);
      expect(find.text('Working…'), findsNothing);
      expect(controller.recordings.map((r) => r.id), contains('r1'));
      expect(controller.notes.single.body, 'keep this');
      controller.close();
    });

    testWidgets(
      'a phone that cannot read a recording is never offered the button',
      (tester) async {
        final transcriber = ScriptedTranscriber(available: false);
        final controller = await openNote(
          tester,
          recordings: <Recording>[clip('r1', 'seed', ms: 400)],
          transcriber: transcriber,
        );

        expect(
          find.byKey(const ValueKey<String>('clip-transcribe-r1')),
          findsNothing,
        );
        expect(find.textContaining('no speech recogniser'), findsOneWidget);
        controller.close();
      },
    );

    testWidgets('deleting one recording keeps the note and the others', (
      tester,
    ) async {
      final controller = await openNote(
        tester,
        recordings: const <Recording>[],
        body: 'the words stay',
      );
      final noteId = controller.notes.single.id;
      await controller.addRecording(
        clip('r1', noteId, at: DateTime(2026, 12, 7, 20)),
      );
      await controller.addRecording(clip('r2', noteId));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('clip-delete-r2')));
      await tester.pumpAndSettle();

      expect(controller.recordings.map((r) => r.id), <String>['r1']);
      expect(controller.notes.single.body, 'the words stay');
      expect(find.byKey(const ValueKey<String>('clip-play-r2')), findsNothing);
      controller.close();
    });

    testWidgets('a play failure is written on the row, not swallowed', (
      tester,
    ) async {
      final player = FakePlayer()
        ..playProblem =
            'Playback did not start. Another app may be holding the audio output.';
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed')],
        player: player,
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-play-r1')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('clip-note-r1')),
        findsOneWidget,
      );
      expect(find.textContaining('Playback did not start'), findsOneWidget);
      controller.close();
    });

    testWidgets('a transcribe that never answers ends with a reason', (
      tester,
    ) async {
      final transcriber = ScriptedTranscriber()
        ..pending = Completer<ClipTranscriptionResult>();
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed')],
        transcriber: transcriber,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('clip-transcribe-r1')),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Working…'), findsOneWidget);

      // The watchdog is armed before the first await, so the row cannot stay
      // on Working for ever even though the phone never answers.
      await tester.pump(const Duration(seconds: 130));
      await tester.pump();

      expect(find.text('Working…'), findsNothing);
      expect(find.textContaining('did not finish in time'), findsWidgets);
      controller.close();
    });

    testWidgets('a recording whose file is gone says so on its row', (
      tester,
    ) async {
      final player = FakePlayer();
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed')],
        player: player,
        repository: LossyRecordings(),
      );

      expect(find.textContaining('missing from this phone'), findsOneWidget);

      // The play button is dead on purpose: nothing is played, and the row
      // already says why.
      await tester.tap(find.byKey(const ValueKey<String>('clip-play-r1')));
      await tester.pumpAndSettle();
      expect(player.plays, 0);
      controller.close();
    });

    testWidgets('a failed transcribe leaves the row able to play', (
      tester,
    ) async {
      final player = FakePlayer();
      final transcriber = ScriptedTranscriber()
        ..failure = 'The recogniser could not read the audio in this recording';
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed')],
        player: player,
        transcriber: transcriber,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('clip-transcribe-r1')),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('could not read the audio'), findsWidgets);
      expect(find.text('Working…'), findsNothing);

      // The transcribe never touched the player, so the row still plays.
      await tester.tap(find.byKey(const ValueKey<String>('clip-play-r1')));
      await tester.pumpAndSettle();
      expect(player.plays, 1);
      expect(find.textContaining('Nothing is loaded'), findsNothing);
      controller.close();
    });
  });
}
