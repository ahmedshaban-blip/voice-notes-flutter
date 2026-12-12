import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' show LocaleName;
import 'package:voicenotesflutter/app/app.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/audio_service.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_service.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/dictation/presentation/widgets/mic_button.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

/// Stands in for the Android recogniser: reports a partial result, then a
/// final one, the way the plugin does.
class ScriptedSpeech extends SpeechService {
  ScriptedSpeech({required this.spoken, this.failWith});

  final String spoken;
  final SpeechProblem? failWith;

  bool listening = false;
  int startCount = 0;
  bool emitted = false;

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
    startCount++;
    final failure = failWith;
    if (failure != null) {
      onProblem(failure);
      return false;
    }
    listening = true;
    onStatus?.call('listening');
    onLevel?.call(4.5);
    if (!emitted) {
      emitted = true;
      onResult(
        SpeechRecognitionResult(
          <SpeechRecognitionWords>[SpeechRecognitionWords(spoken, null, 0.9)],
          ResultType.finalResult.value,
        ),
      );
      onStatus?.call('done');
    }
    return true;
  }

  @override
  Future<void> stop() async {
    listening = false;
  }

  @override
  Future<void> cancel() async {
    listening = false;
  }
}


/// Stands in for a long dictation on Android: the recogniser reports interim
/// text only, and ends the session on its own after each stretch without ever
/// sending a final result. The app has to keep every stretch.
class SessionSpeech extends SpeechService {
  SessionSpeech(this.sessions);

  /// One entry per listening session: the interim results it reports, in order.
  final List<List<String>> sessions;

  int startCount = 0;
  int _session = 0;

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
    startCount++;
    onStatus?.call('listening');
    final index = _session < sessions.length ? _session : sessions.length - 1;
    _session++;
    for (final words in sessions[index]) {
      onResult(
        SpeechRecognitionResult(
          <SpeechRecognitionWords>[SpeechRecognitionWords(words, null, 0.9)],
          ResultType.partial.value,
        ),
      );
    }
    // Every stretch but the last ends by itself, with no final result.
    if (index < sessions.length - 1) onStatus?.call('done');
    return true;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}
}


/// Plays a scripted sequence of recogniser callbacks, one list per listening
/// session, so a test can reproduce exactly what Android does: guesses that
/// grow, guesses that start over, sessions that end on their own with no final
/// result at all.
class CueSpeech extends SpeechService {
  CueSpeech(this.sessions);

  /// Each entry is one listening session: (kind, words) pairs where kind is
  /// 'partial', 'final' or 'done'.
  final List<List<(String, String)>> sessions;

  int startCount = 0;
  int _index = 0;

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
    startCount++;
    onStatus?.call('listening');
    final index = _index < sessions.length ? _index : sessions.length - 1;
    _index++;
    for (final (kind, words) in sessions[index]) {
      if (kind == 'done') {
        onStatus?.call('done');
        continue;
      }
      onResult(
        SpeechRecognitionResult(
          <SpeechRecognitionWords>[SpeechRecognitionWords(words, null, 0.9)],
          kind == 'final'
              ? ResultType.finalResult.value
              : ResultType.partial.value,
        ),
      );
    }
    return true;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}
}

/// The dictation audio recorder refuses in these tests: they are about the
/// words landing in the note, and the real plugin has no platform side here.
class RefusingRecorder extends AudioRecorderService {
  @override
  Future<bool> hasPermission() async => false;

  @override
  Future<bool> start(String path) async => false;

  @override
  Future<int> stop() async => 0;

  @override
  Future<void> cancel() async {}

  @override
  Future<void> dispose() async {}
}

Future<NotesCubit> pumpEditor(
  WidgetTester tester,
  SpeechService speech, {
  String body = '',
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);

  final controller = NotesCubit(store: MemoryNotesRepository(), recordingsRepository: MemoryRecordingsRepository());
  await controller.load();
  controller.importNotes(<Note>[
    Note(
      id: 'n1',
      title: 'ملاحظة',
      body: body,
      created: DateTime(2026, 12, 7, 8),
      updated: DateTime(2026, 12, 7, 8),
    ),
  ]);
  controller.select('n1');
  await tester.pumpWidget(
    VoiceNotesApp(
      controller: controller,
      speechService: speech,
      recorder: RefusingRecorder(),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

String bodyText(WidgetTester tester) {
  final field = tester.widget<TextField>(
    find.byKey(const ValueKey<String>('note-body')),
  );
  return field.controller!.text;
}

void main() {
  testWidgets('dictated words land in the note', (tester) async {
    final speech = ScriptedSpeech(spoken: 'واشتري خبز');
    final controller = await pumpEditor(tester, speech, body: 'قائمة');

    await tester.tap(find.byType(MicButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    expect(speech.startCount, greaterThan(0));
    expect(bodyText(tester), 'قائمة واشتري خبز');
    expect(controller.notes.single.body, 'قائمة واشتري خبز');

    await tester.tap(find.byType(MicButton));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('dictate')), findsOneWidget);
    // Let the debounced save fire so the test ends without pending timers.
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('dictation inserts at the caret, not at the end', (tester) async {
    final speech = ScriptedSpeech(spoken: 'بكرة');
    await pumpEditor(tester, speech, body: 'أكلم محمد الصبح');

    final field = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('note-body')),
    );
    field.controller!.selection = const TextSelection.collapsed(offset: 4);

    await tester.tap(find.byType(MicButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    expect(bodyText(tester), 'أكلم بكرة محمد الصبح');
    await tester.tap(find.byType(MicButton));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a permission failure is shown instead of silence',
      (tester) async {
    final speech = ScriptedSpeech(
      spoken: '',
      failWith: const SpeechProblem(
        SpeechProblemKind.permission,
        'Microphone permission is off. Allow it in Android settings, then try again.',
      ),
    );
    await pumpEditor(tester, speech);

    await tester.tap(find.byType(MicButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    expect(find.textContaining('Microphone permission is off'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('dictate')), findsOneWidget);
  });

  testWidgets('holding the mic dictates and releasing stops', (tester) async {
    final speech = ScriptedSpeech(spoken: 'ملاحظة صوتية');
    await pumpEditor(tester, speech);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(MicButton)),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(speech.startCount, greaterThan(0));
    expect(bodyText(tester), 'ملاحظة صوتية');

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('dictate')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a long dictation that never sends a final result still lands',
      (tester) async {
    final speech = SessionSpeech(<List<String>>[
      <String>['واحد', 'واحد اتنين'],
      <String>['تلاتة', 'تلاتة اربعة'],
      <String>['خمسة'],
    ]);
    await pumpEditor(tester, speech, body: 'قائمة');

    // First stretch: interim only, then the recogniser ends the session.
    await tester.tap(find.byType(MicButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(bodyText(tester), 'قائمة واحد اتنين');

    // The app restarts on its own; the second stretch must be kept too.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 60));
    expect(bodyText(tester), 'قائمة واحد اتنين تلاتة اربعة');

    // Third stretch is still open when he stops: it must be flushed, not lost.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.byType(MicButton));
    await tester.pumpAndSettle();
    expect(bodyText(tester), 'قائمة واحد اتنين تلاتة اربعة خمسة');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a guess that starts over keeps the words before it',
      (tester) async {
    final speech = CueSpeech(<List<(String, String)>>[
      <(String, String)>[
        ('partial', 'الجزء الأول'),
        // The recogniser drops its first guess and starts again: this is what
        // happens after a pause, and the first part must not be lost.
        ('partial', 'الجزء التاني'),
        ('partial', 'الجزء التاني كمان'),
        ('done', ''),
      ],
    ]);
    await pumpEditor(tester, speech, body: 'قائمة');

    await tester.tap(find.byType(MicButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    expect(bodyText(tester), 'قائمة الجزء الأول الجزء التاني كمان');
    await tester.tap(find.byType(MicButton));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('speak, pause, speak, pause, speak, then stop keeps everything',
      (tester) async {
    final speech = CueSpeech(<List<(String, String)>>[
      <(String, String)>[('partial', 'أول حاجة'), ('done', '')],
      <(String, String)>[('partial', 'تاني حاجة'), ('done', '')],
      <(String, String)>[('partial', 'تالت حاجة')],
    ]);
    await pumpEditor(tester, speech, body: 'قائمة');

    await tester.tap(find.byType(MicButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(bodyText(tester), 'قائمة أول حاجة');

    // The recogniser ends the session after each pause; the app reopens it.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 60));
    expect(bodyText(tester), 'قائمة أول حاجة تاني حاجة');

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 60));
    expect(bodyText(tester), 'قائمة أول حاجة تاني حاجة تالت حاجة');

    await tester.tap(find.byType(MicButton));
    await tester.pumpAndSettle();
    expect(bodyText(tester), 'قائمة أول حاجة تاني حاجة تالت حاجة');
    await tester.pump(const Duration(seconds: 1));
  });
}
