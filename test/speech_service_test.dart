import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_service.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

/// The phone's recogniser, scripted: it opens a session when asked and lets go
/// only when this test says so, which is how the plugin behaves on Android.
class _ScriptedEngine extends SpeechToText {
  _ScriptedEngine() : super.withMethodChannel();

  final List<String> calls = <String>[];
  SpeechStatusListener? status;
  bool open = false;
  int listens = 0;

  @override
  Future<bool> initialize({
    SpeechErrorListener? onError,
    SpeechStatusListener? onStatus,
    debugLogging = false,
    Duration finalTimeout = SpeechToText.defaultFinalTimeout,
    List<SpeechConfigOption>? options,
  }) async {
    status = onStatus;
    return true;
  }

  @override
  Future<bool> get hasPermission async => true;

  @override
  Future listen({
    SpeechResultListener? onResult,
    Duration? listenFor,
    Duration? pauseFor,
    String? localeId,
    SpeechSoundLevelChange? onSoundLevelChange,
    cancelOnError = false,
    partialResults = true,
    onDevice = false,
    ListenMode listenMode = ListenMode.confirmation,
    sampleRate = 0,
    SpeechListenOptions? listenOptions,
  }) async {
    listens++;
    calls.add('listen');
    open = true;
    status?.call('listening');
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
  }

  @override
  Future<void> cancel() async {
    calls.add('cancel');
  }

  @override
  bool get isListening => open;

  /// The recogniser lets go of the session, as the plugin reports it.
  void endSession() {
    open = false;
    status?.call('notListening');
  }
}

Future<bool> listen(SpeechService speech) => speech.startListening(
  localeId: 'ar-EG',
  onResult: (SpeechRecognitionResult result) {},
  onProblem: (SpeechProblem problem) {},
);

void main() {
  group('one session at a time', () {
    test('a second listen waits for the first session to end', () async {
      final engine = _ScriptedEngine();
      final speech = SpeechService(engine: engine);

      expect(await listen(speech), isTrue);
      expect(engine.listens, 1);

      // The plugin has the session open. Starting the next listen on top of it
      // is what Android answers with ERROR_CLIENT, so it must wait.
      var second = false;
      final next = listen(speech).then((bool value) {
        second = true;
        return value;
      });
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(second, isFalse);
      expect(engine.listens, 1);

      engine.endSession();
      expect(await next, isTrue);
      expect(engine.listens, 2);
    });

    test('a stop is finished before the next listen starts', () async {
      final engine = _ScriptedEngine();
      final speech = SpeechService(engine: engine);

      expect(await listen(speech), isTrue);
      engine.endSession();
      await speech.stop();

      expect(await listen(speech), isTrue);
      expect(engine.calls, <String>['listen', 'stop', 'listen']);
    });

    test(
      'a session the plugin never closes is ended, not waited on for ever',
      () async {
        final engine = _ScriptedEngine();
        final speech = SpeechService(engine: engine);

        expect(await listen(speech), isTrue);
        // The plugin opens the session and then says nothing about it ending,
        // which is the state a stale recogniser leaves behind.
        final started = await listen(speech);

        expect(started, isTrue);
        expect(engine.calls, contains('cancel'));
        expect(engine.listens, 2);
      },
    );
  });

  group('what the recogniser actually said', () {
    test('a dropped session is not blamed on the microphone', () {
      final speech = SpeechService(engine: _ScriptedEngine());
      final problem = speech.mapError('error_client');

      expect(problem.kind, SpeechProblemKind.session);
      expect(problem.message.toLowerCase(), isNot(contains('microphone')));
      expect(problem.message, contains('dropped the session'));
    });

    test('the audio error the plugin really sends is understood', () {
      final speech = SpeechService(engine: _ScriptedEngine());

      // The Android plugin spells this one `error_audio_error`; the old
      // `error_audio` case never matched anything.
      expect(
        speech.mapError('error_audio_error').kind,
        SpeechProblemKind.audio,
      );
      expect(
        speech.mapError('error_audio_error').message,
        contains('could not record audio'),
      );
    });

    test('a busy recogniser, a permission error and an unknown code each say '
        'their own thing', () {
      final speech = SpeechService(engine: _ScriptedEngine());

      expect(speech.mapError('error_busy').kind, SpeechProblemKind.busy);
      expect(
        speech.mapError('error_permission').kind,
        SpeechProblemKind.permission,
      );
      expect(speech.mapError('error_no_match').isSilence, isTrue);
      // `error_unknown (12)` carries the Android code, which is worth showing.
      expect(speech.mapError('error_unknown (12)').message, contains('12'));
    });
  });
}
