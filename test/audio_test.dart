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

  @override
  Future<bool> hasPermission() async => accepts;

  @override
  Future<bool> start(String path) async {
    starts++;
    return accepts;
  }

  @override
  Future<int> stop() async {
    stops++;
    return accepts ? 4200 : 0;
  }

  @override
  Future<void> cancel() async {
    cancelled = true;
  }

  @override
  Future<void> dispose() async {}
}

class FakePlayer extends AudioPlayerService {
  String? loaded;
  bool loadOk = true;
  int plays = 0;

  @override
  Future<bool> load(String path, {void Function()? onChange}) async {
    loaded = path;
    total = const Duration(seconds: 4);
    onChange?.call();
    return loadOk;
  }

  @override
  Future<void> play() async {
    plays++;
    playing = !playing;
  }

  @override
  Future<void> stop() async {
    playing = false;
    position = Duration.zero;
  }

  @override
  Future<void> dispose() async {}
}

class ScriptedSpeech extends SpeechService {
  void Function(SpeechRecognitionResult result)? _onResult;
  void Function(String status)? _onStatus;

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
    _onResult = onResult;
    _onStatus = onStatus;
    onStatus?.call('listening');
    return true;
  }

  void say(String words, {bool finalResult = true}) {
    _onResult?.call(
      SpeechRecognitionResult(
        <SpeechRecognitionWords>[SpeechRecognitionWords(words, null, 0.9)],
        finalResult ? ResultType.finalResult.value : ResultType.partial.value,
      ),
    );
  }

  void end() => _onStatus?.call('done');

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
    testWidgets('a note with audio shows the saved audio strip', (tester) async {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      binding.platformDispatcher.implicitView!.physicalSize =
          const Size(1080, 2340);
      binding.platformDispatcher.implicitView!.devicePixelRatio = 2.625;

      final store = MemoryNotesStore();
      final audio = MemoryRecordingsRepository();
      final controller = NotesController(store: store, recordings: audio);
      await controller.load();
      final a = controller.createNote();
      controller.editNote(a.id, title: 'With audio');
      await controller.addRecording(Recording(
        id: 'r1',
        noteId: a.id,
        fileName: 'r1.m4a',
        durationMs: 4200,
        created: DateTime(2026, 12, 7, 20),
      ));
      controller.select(a.id);
      final player = FakePlayer();

      await tester.pumpWidget(
        VoiceNotesApp(
          controller: controller,
          speechService: ScriptedSpeech(),
          recorder: FakeRecorder(),
          player: player,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Saved audio'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('audio-retranscribe')),
          findsOneWidget);
      expect(player.loaded, contains('r1.m4a'));

      await tester.tap(find.byKey(const ValueKey<String>('audio-play')));
      await tester.pumpAndSettle();
      expect(player.plays, 1);
      controller.dispose();
    });

    testWidgets('re-transcribe plays the audio and writes what it hears',
        (tester) async {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      binding.platformDispatcher.implicitView!.physicalSize =
          const Size(1080, 2340);
      binding.platformDispatcher.implicitView!.devicePixelRatio = 2.625;

      final controller = NotesController(
        store: MemoryNotesStore(),
        recordings: MemoryRecordingsRepository(),
      );
      await controller.load();
      final a = controller.createNote();
      controller.editNote(a.id, title: 'Retry', body: 'keep this');
      await controller.addRecording(Recording(
        id: 'r1',
        noteId: a.id,
        fileName: 'r1.m4a',
        durationMs: 400,
        created: DateTime(2026, 12, 7, 20),
      ));
      controller.select(a.id);
      final speech = ScriptedSpeech();
      final player = FakePlayer();

      await tester.pumpWidget(
        VoiceNotesApp(
          controller: controller,
          speechService: speech,
          recorder: FakeRecorder(),
          player: player,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('audio-retranscribe')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(player.plays, greaterThanOrEqualTo(1));

      speech.say('words from the saved audio');
      await tester.pump();

      final body = controller.notes.single.body;
      expect(body, contains('keep this'));
      expect(body, contains('words from the saved audio'));
      controller.dispose();
    });
  });
}
