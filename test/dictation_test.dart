import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' show LocaleName;
import 'package:voicenotesflutter/app.dart';
import 'package:voicenotesflutter/data/notes_store.dart';
import 'package:voicenotesflutter/models/note.dart';
import 'package:voicenotesflutter/services/speech_service.dart';
import 'package:voicenotesflutter/state/notes_controller.dart';
import 'package:voicenotesflutter/widgets/mic_button.dart';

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

Future<NotesController> pumpEditor(
  WidgetTester tester,
  SpeechService speech, {
  String body = '',
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);

  final controller = NotesController(store: MemoryNotesStore());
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
    VoiceNotesApp(controller: controller, speechService: speech),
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
    expect(find.text('Dictate'), findsOneWidget);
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
    expect(find.text('Dictate'), findsOneWidget);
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
    expect(find.text('Dictate'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });
}
