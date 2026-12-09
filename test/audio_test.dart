import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' show LocaleName;
import 'package:voicenotesflutter/app.dart';
import 'package:voicenotesflutter/data/notes_store.dart';
import 'package:voicenotesflutter/data/recordings_repository.dart';
import 'package:voicenotesflutter/models/note.dart';
import 'package:voicenotesflutter/models/recording.dart';
import 'package:voicenotesflutter/services/audio_service.dart';
import 'package:voicenotesflutter/services/backup_service.dart';
import 'package:voicenotesflutter/services/speech_service.dart';
import 'package:voicenotesflutter/state/notes_controller.dart';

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

/// A player whose play() never answers: the transcribe must still end.
class HangingPlayer extends FakePlayer {
  @override
  Future<String?> play({
    Duration confirmWindow = const Duration(milliseconds: 2500),
  }) {
    plays++;
    return Completer<String?>().future;
  }
}

/// A repository whose audio files have gone missing from the phone.
class LossyRecordings extends MemoryRecordingsRepository {
  @override
  Future<String?> fileProblem(String fileName) async =>
      'The audio file is missing from this phone.';
}

class ScriptedSpeech extends SpeechService {
  void Function(SpeechRecognitionResult result)? _onResult;
  void Function(String status)? _onStatus;
  void Function(SpeechProblem problem)? _onProblem;
  int starts = 0;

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
    starts++;
    _onResult = onResult;
    _onStatus = onStatus;
    _onProblem = onProblem;
    onStatus?.call('listening');
    return true;
  }

  /// The recogniser gives up, exactly as the service reported it on his phone.
  void fail(SpeechProblem problem) => _onProblem?.call(problem);

  void say(String words, {bool finalResult = true}) {
    _onResult?.call(
      SpeechRecognitionResult(
        <SpeechRecognitionWords>[SpeechRecognitionWords(words, null, 0.9)],
        finalResult ? ResultType.finalResult.value : ResultType.partial.value,
      ),
    );
  }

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
    late MemoryNotesStore store;
    late MemoryRecordingsRepository audio;
    late NotesController controller;

    setUp(() async {
      store = MemoryNotesStore();
      audio = MemoryRecordingsRepository();
      controller = NotesController(store: store, recordings: audio);
      await controller.load();
    });

    tearDown(() => controller.dispose());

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
      await controller.addRecording(Recording(
        id: 'r2',
        noteId: a.id,
        fileName: 'r2.m4a',
        durationMs: 9000,
        created: DateTime(2026, 12, 7, 21),
      ));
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
      await controller.addRecording(Recording(
        id: 'r2',
        noteId: a.id,
        fileName: 'r2.m4a',
        durationMs: 1000,
        created: DateTime(2026, 12, 7, 21),
      ));

      await controller.removeRecording('r2');

      expect(controller.recordings.map((r) => r.id), <String>['r1']);
      expect(controller.notes.single.title, 'Keep me');
    });

    test('a reload drops audio whose note is gone, and keeps the rest', () async {
      final a = controller.createNote();
      await controller.addRecording(recording('r1', a.id));
      await controller.flush();
      expect(audio.index.recordings.length, 1);

      // The note disappears from the notes file behind the app's back.
      final fresh = NotesController(
        store: MemoryNotesStore(),
        recordings: audio,
      );
      await fresh.load();
      expect(fresh.recordings, isEmpty);
      expect(audio.index.recordings, isEmpty);
      fresh.dispose();
    });

    test('a note survives a missing audio file', () async {
      final a = controller.createNote();
      controller.editNote(a.id, title: 'Still here');
      await controller.addRecording(recording('r1', a.id));
      await controller.flush();

      final fresh = NotesController(store: store, recordings: MemoryRecordingsRepository());
      await fresh.load();
      expect(fresh.notes.single.title, 'Still here');
      expect(fresh.latestRecordingFor(a.id), isNull);
      fresh.dispose();
    });
  });

  group('backup', () {
    test('the JSON backup carries notes and collections, not audio', () {
      final document = NotesController(store: MemoryNotesStore()).document;
      final encoded = document.toJson().toString();
      expect(encoded.contains('m4a'), isFalse);
      expect(encoded.contains('recordings'), isFalse);
      // The decoder reads a backup back without inventing audio.
      final restored = decodeBackup('{"version":2,"notes":[],"collections":[]}');
      expect(restored.notes, isEmpty);
    });
  });

  group('editor', () {
    Future<NotesController> openNote(
      WidgetTester tester, {
      required List<Recording> recordings,
      FakePlayer? player,
      FakeRecorder? recorder,
      ScriptedSpeech? speech,
      MemoryRecordingsRepository? repository,
      String body = '',
    }) async {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      binding.platformDispatcher.implicitView!.physicalSize =
          const Size(1080, 2340);
      binding.platformDispatcher.implicitView!.devicePixelRatio = 2.625;

      final controller = NotesController(
        store: MemoryNotesStore(),
        recordings: repository ?? MemoryRecordingsRepository(),
      );
      await controller.load();
      final note = controller.createNote();
      controller.editNote(note.id, title: 'With audio', body: body);
      for (final recording in recordings) {
        // The seeds carry a placeholder note id; they belong to this note.
        await controller.addRecording(Recording(
          id: recording.id,
          noteId: note.id,
          fileName: recording.fileName,
          durationMs: recording.durationMs,
          created: recording.created,
          source: recording.source,
        ));
      }
      controller.select(note.id);

      await tester.pumpWidget(
        VoiceNotesApp(
          controller: controller,
          speechService: speech ?? ScriptedSpeech(),
          recorder: recorder ?? FakeRecorder(),
          player: player ?? FakePlayer(),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    Recording clip(String id, String noteId,
            {int ms = 4000, DateTime? at, RecordingSource? source}) =>
        Recording(
          id: id,
          noteId: noteId,
          fileName: '$id.m4a',
          durationMs: ms,
          created: at ?? DateTime(2026, 12, 8, 7),
          source: source ?? RecordingSource.standalone,
        );

    testWidgets('every recording gets its own row and the row plays its file',
        (tester) async {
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
      expect(find.textContaining('0:00 / 0:09'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('clip-play-r1')));
      await tester.pumpAndSettle();
      expect(player.loaded, contains('r1.m4a'));
      expect(player.plays, 1);
      controller.dispose();
    });

    testWidgets('the record button keeps a voice clip in the note',
        (tester) async {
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
      expect(find.textContaining('Stop  ·'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('clip-record')));
      await tester.pumpAndSettle();

      expect(recorder.stops, 1);
      expect(controller.recordings.length, 1);
      expect(controller.recordings.single.source, RecordingSource.standalone);
      expect(controller.recordings.single.durationMs, 4200);
      expect(find.byKey(ValueKey<String>('clip-play-${controller.recordings.single.id}')),
          findsOneWidget);
      controller.dispose();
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
      expect(find.textContaining('Stop  ·'), findsOneWidget);

      recorder.fakeElapsed = const Duration(seconds: 3);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.textContaining('0:03'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('clip-record')));
      await tester.pumpAndSettle();
      expect(recorder.stops, 1);
      expect(controller.recordings.length, 1);
      expect(controller.recordings.single.durationMs, 4200);
      controller.dispose();
    });

    testWidgets('a recorder that opens but never captures says so',
        (tester) async {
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
      controller.dispose();
    });

    testWidgets('a recording the phone ends says why and keeps what it got',
        (tester) async {
      final recorder = FakeRecorder();
      final controller = await openNote(
        tester,
        recordings: const <Recording>[],
        recorder: recorder,
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-record')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Stop  ·'), findsOneWidget);

      recorder.onStopped?.call(
        'the phone ended the recording: the microphone was taken',
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('microphone was taken'), findsWidgets);
      expect(controller.recordings.length, 1);
      controller.dispose();
    });

    testWidgets('a recording that captured nothing leaves no row',
        (tester) async {
      final controller = await openNote(
        tester,
        recordings: const <Recording>[],
        recorder: FakeRecorder(accepts: false),
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-record')));
      await tester.pumpAndSettle();

      // No microphone permission: nothing is saved and the note says why.
      expect(controller.recordings, isEmpty);
      expect(find.textContaining('Microphone permission is off'), findsOneWidget);
      controller.dispose();
    });

    testWidgets('transcribe plays the clip out loud and keeps the words',
        (tester) async {
      final player = FakePlayer();
      final speech = ScriptedSpeech();
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed', ms: 400)],
        player: player,
        speech: speech,
        body: 'keep this',
      );
      final noteId = controller.notes.single.id;
      await controller.addRecording(clip('r2', noteId, ms: 400));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('clip-transcribe-r2')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // One recogniser, the phone's own: the clip plays out loud beside it.
      expect(speech.starts, 1);
      expect(player.plays, 1);
      expect(find.textContaining('Playing the recording out loud'), findsOneWidget);

      speech.say('words it heard from the speaker');
      await tester.pump();
      // The clip plays out, then the session closes.
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();

      final body = controller.notes.single.body;
      expect(body, contains('keep this'));
      expect(body, contains('words it heard from the speaker'));
      // The audio stayed exactly where it was.
      expect(controller.recordings.map((r) => r.id), contains('r2'));
      expect(find.text('Working…'), findsNothing);
      controller.dispose();
    });

    testWidgets('a dropped connection is retried once', (tester) async {
      final player = FakePlayer();
      final speech = ScriptedSpeech();
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed', ms: 400)],
        player: player,
        speech: speech,
        body: 'keep this',
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-transcribe-r1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(speech.starts, 1);

      // Exactly what his phone showed: the service drops the session.
      speech.fail(const SpeechProblem(
        SpeechProblemKind.server,
        'The speech service dropped its connection',
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(speech.starts, 2);

      speech.say('words from the second try');
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();

      expect(controller.notes.single.body, contains('words from the second try'));
      expect(controller.recordings.map((r) => r.id), contains('r1'));
      controller.dispose();
    });

    testWidgets('a recogniser that keeps dropping says so on the row',
        (tester) async {
      final player = FakePlayer();
      final speech = ScriptedSpeech();
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed', ms: 400)],
        player: player,
        speech: speech,
        body: 'keep this',
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-transcribe-r1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      speech.fail(const SpeechProblem(
        SpeechProblemKind.server,
        'The speech service dropped its connection',
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      speech.fail(const SpeechProblem(
        SpeechProblemKind.server,
        'The speech service dropped its connection',
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('dropped its connection'), findsWidgets);
      expect(find.text('Working…'), findsNothing);
      // The audio is still there, and the row can still play it.
      expect(controller.recordings.map((r) => r.id), contains('r1'));
      expect(find.byKey(const ValueKey<String>('clip-play-r1')), findsOneWidget);
      controller.dispose();
    });

    testWidgets('a session the recogniser ends itself keeps the transcribe going',
        (tester) async {
      final speech = ScriptedSpeech();
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed', ms: 400)],
        speech: speech,
        body: 'keep this',
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-transcribe-r1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(speech.starts, 1);

      // Android ends a recogniser session after a pause, in the middle of the
      // clip. The transcribe picks the session back up instead of giving up,
      // and it does not blame the microphone for it.
      speech.endedByPhone();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(speech.starts, 2);
      expect(find.textContaining('microphone is not available'), findsNothing);

      speech.say('words from the second session');
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();

      expect(controller.notes.single.body, contains('words from the second session'));
      expect(controller.recordings.map((r) => r.id), contains('r1'));
      controller.dispose();
    });

    testWidgets('a recogniser that refused the session is retried once',
        (tester) async {
      final speech = ScriptedSpeech();
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed', ms: 400)],
        speech: speech,
        body: 'keep this',
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-transcribe-r1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(speech.starts, 1);

      // What his phone reported: Android ERROR_CLIENT, which our own words
      // used to print as "the microphone is not available".
      speech.fail(const SpeechProblem(
        SpeechProblemKind.session,
        'The recogniser dropped the session before it started',
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(speech.starts, 2);

      speech.say('words from the retry');
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();

      expect(controller.notes.single.body, contains('words from the retry'));
      expect(find.textContaining('microphone is not available'), findsNothing);
      controller.dispose();
    });

    testWidgets('deleting one recording keeps the note and the others',
        (tester) async {
      final controller = await openNote(
        tester,
        recordings: const <Recording>[],
        body: 'the words stay',
      );
      final noteId = controller.notes.single.id;
      await controller.addRecording(clip('r1', noteId, at: DateTime(2026, 12, 7, 20)));
      await controller.addRecording(clip('r2', noteId));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('clip-delete-r2')));
      await tester.pumpAndSettle();

      expect(controller.recordings.map((r) => r.id), <String>['r1']);
      expect(controller.notes.single.body, 'the words stay');
      expect(find.byKey(const ValueKey<String>('clip-play-r2')), findsNothing);
      controller.dispose();
    });

    testWidgets('a play failure is written on the row, not swallowed',
        (tester) async {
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

      expect(find.byKey(const ValueKey<String>('clip-note-r1')), findsOneWidget);
      expect(find.textContaining('Playback did not start'), findsOneWidget);
      controller.dispose();
    });

    testWidgets('when the clip does not play the microphone is never opened',
        (tester) async {
      final player = FakePlayer()
        ..playProblem = 'The clip did not start playing, so the phone heard nothing.';
      final speech = ScriptedSpeech();
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed')],
        player: player,
        speech: speech,
        body: 'keep this',
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-transcribe-r1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(speech.starts, 0);
      expect(find.text('Working…'), findsNothing);
      expect(find.textContaining('Nothing was transcribed'), findsOneWidget);
      expect(controller.notes.single.body, 'keep this');
      controller.dispose();
    });

    testWidgets('a transcribe that never answers ends with a reason',
        (tester) async {
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed')],
        player: HangingPlayer(),
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-transcribe-r1')));
      await tester.pump();
      await tester.pump();
      expect(find.text('Working…'), findsOneWidget);

      // The watchdog is armed before the first await, so the row cannot stay
      // on Working for ever even though the phone never answers.
      await tester.pump(const Duration(seconds: 40));
      await tester.pump();

      expect(find.text('Working…'), findsNothing);
      expect(find.textContaining('did not answer in time'), findsWidgets);
      controller.dispose();
    });

    testWidgets('a recording whose file is gone says so on its row',        (tester) async {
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
      controller.dispose();
    });

    testWidgets('a failed transcribe leaves the row able to play',
        (tester) async {
      final player = FakePlayer();
      final speech = ScriptedSpeech();
      final controller = await openNote(
        tester,
        recordings: <Recording>[clip('r1', 'seed')],
        player: player,
        speech: speech,
      );

      await tester.tap(find.byKey(const ValueKey<String>('clip-transcribe-r1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      speech.fail(const SpeechProblem(
        SpeechProblemKind.audio,
        'The microphone is not available',
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(player.plays, greaterThanOrEqualTo(1));
      expect(find.textContaining('The microphone is not available'), findsWidgets);

      // Stopping the player at the end of the transcribe must not unload the
      // file: the play button has to work on the next tap.
      await tester.tap(find.byKey(const ValueKey<String>('clip-play-r1')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Nothing is loaded'), findsNothing);
      controller.dispose();
    });
  });
}
