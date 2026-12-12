import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';
import 'package:voicenotesflutter/features/dictation/domain/services/speech_engine.dart';
import 'package:voicenotesflutter/features/dictation/data/models/speech_problem_mapper.dart';
import 'package:voicenotesflutter/features/dictation/data/models/speech_readiness.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_session_gate.dart';

/// Thin wrapper over `speech_to_text`, which talks to the native Android
/// `SpeechRecognizer` service. Nothing here goes through a WebView.
///
/// Three things are kept apart because they fail apart: whether the phone has
/// a recogniser at all ([SpeechReadiness]), whether a session is still closing
/// ([SpeechSessionGate]), and what a code the phone sent means
/// ([speechProblemFor]).
class SpeechService implements SpeechEngine {
  SpeechService({SpeechToText? engine}) : _engine = engine ?? SpeechToText() {
    _readiness = SpeechReadiness(
      _engine,
      mapError: mapError,
      onProblem: (SpeechProblem problem) => _onProblem?.call(problem),
      onStatus: _onEngineStatus,
    );
  }

  final SpeechToText _engine;

  late final SpeechReadiness _readiness;

  /// One session at a time, gated on the plugin's own status channel.
  final SpeechSessionGate _gate = SpeechSessionGate();

  bool get isReady => _readiness.isReady;
  SpeechProblem? get initProblem => _readiness.initProblem;
  bool get isListening => _engine.isListening;

  void Function(SpeechRecognitionResult result)? _onResult;
  void Function(double level)? _onLevel;
  void Function(SpeechProblem problem)? _onProblem;
  void Function(String status)? _onStatus;

  /// The sentence for a code the phone reported.
  SpeechProblem mapError(String code) => speechProblemFor(code);

  /// The dictation path, in the domain's words.
  @override
  Future<bool> startDictation({
    required String localeId,
    required void Function(String words, bool isFinal) onResult,
    required void Function(SpeechProblem problem) onProblem,
    void Function(double level)? onLevel,
    void Function(String status)? onStatus,
  }) =>
      startSession(
        localeId: localeId,
        onResult: (SpeechRecognitionResult result) =>
            onResult(result.recognizedWords, result.finalResult),
        onProblem: onProblem,
        onLevel: onLevel,
        onStatus: onStatus,
      );

  /// The clip transcription path, in the domain's words. The recogniser hands
  /// back a plugin result; this is the one place that shape is unpacked.
  @override
  Future<bool> startClipSession({
    required String localeId,
    required void Function(String words, bool isFinal) onResult,
    required void Function(SpeechProblem problem) onProblem,
    Duration pauseFor = const Duration(seconds: 8),
    Duration listenFor = const Duration(minutes: 5),
    void Function(double level)? onLevel,
    void Function(String status)? onStatus,
  }) =>
      startSession(
        localeId: localeId,
        pauseFor: pauseFor,
        listenFor: listenFor,
        onResult: (SpeechRecognitionResult result) =>
            onResult(result.recognizedWords.trim(), result.finalResult),
        onProblem: onProblem,
        onLevel: onLevel,
        onStatus: onStatus,
      );

  /// Initialises the recogniser once and reports whether the phone has a
  /// usable speech service at all.
  @override
  Future<bool> ensureReady() => _readiness.ensureReady();

  Future<List<LocaleName>> availableLocales() => _readiness.availableLocales();

  /// Starts a listening session. Returns false when it could not start, after
  /// reporting the reason through [onProblem].
  Future<bool> startListening({
    required String localeId,
    required void Function(SpeechRecognitionResult result) onResult,
    required void Function(SpeechProblem problem) onProblem,
    void Function(double level)? onLevel,
    void Function(String status)? onStatus,
  }) =>
      startSession(
        localeId: localeId,
        onResult: onResult,
        onProblem: onProblem,
        onLevel: onLevel,
        onStatus: onStatus,
      );

  /// The same session with its own limits. [pauseFor] is how long a silence has
  /// to last before the recogniser ends the session, and [listenFor] its own
  /// ceiling on one session. Dictation keeps the defaults; a transcribe widens
  /// both, because a clip can hold a long pause and is played at its own pace.
  Future<bool> startSession({
    required String localeId,
    required void Function(SpeechRecognitionResult result) onResult,
    required void Function(SpeechProblem problem) onProblem,
    void Function(double level)? onLevel,
    void Function(String status)? onStatus,
    Duration pauseFor = const Duration(seconds: 4),
    Duration listenFor = const Duration(minutes: 5),
  }) async {
    _onResult = onResult;
    _onProblem = onProblem;
    _onLevel = onLevel;
    _onStatus = onStatus;

    if (!await _readiness.ensureReady()) {
      onProblem(_readiness.initProblem!);
      return false;
    }

    try {
      if (!await _engine.hasPermission) {
        onProblem(const SpeechProblem(
          SpeechProblemKind.permission,
          'Microphone permission is off. Allow it in Android settings, then try again.',
        ));
        return false;
      }
    } catch (_) {
      // Some Android builds throw instead of answering; let listen() try.
    }

    await _gate.waitForIdle(_engine.cancel);

    try {
      await _engine.listen(
        onResult: (result) => _onResult?.call(result),
        onSoundLevelChange: (level) => _onLevel?.call(level),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
          pauseFor: pauseFor,
          listenFor: listenFor,
          localeId: localeId,
        ),
      );
      return true;
    } catch (error) {
      onProblem(SpeechProblem(
        SpeechProblemKind.other,
        'Could not start the microphone: $error',
      ));
      return false;
    }
  }

  /// Ends the session and lets the recogniser return its final result.
  @override
  Future<void> stop() => _gate.end(_engine.stop);

  /// Ends the session and drops the pending result.
  @override
  Future<void> cancel() => _gate.end(_engine.cancel);

  /// The plugin's own status channel. It is the only trustworthy word on
  /// whether a session is open, so the next listen is gated on it.
  void _onEngineStatus(String status) {
    _gate.note(status);
    _onStatus?.call(status);
  }
}
