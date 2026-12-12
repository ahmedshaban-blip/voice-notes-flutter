import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

/// What the rest of the app may ask of the phone's speech recogniser.
///
/// The recogniser itself is a plugin, and a plugin type in the domain would
/// pull the platform into every feature that transcribes a clip. So this
/// contract speaks in words, flags and problems, and the implementation adapts
/// the plugin to it: `SpeechService` in the data layer is the only file that
/// knows `speech_to_text` exists.
abstract interface class SpeechEngine {
  /// Initialises the recogniser once and reports whether the phone has a
  /// usable speech service at all.
  Future<bool> ensureReady();

  /// Starts a dictation session: the words arrive through [onResult] as the
  /// recogniser revises them, with a flag saying whether the sentence is
  /// finished. Dictation keeps the recogniser's own limits.
  Future<bool> startDictation({
    required String localeId,
    required void Function(String words, bool isFinal) onResult,
    required void Function(SpeechProblem problem) onProblem,
    void Function(double level)? onLevel,
    void Function(String status)? onStatus,
  });

  /// Starts a session with its own limits, for a clip being transcribed.
  /// [onResult] reports the words so far with a flag saying whether the
  /// recogniser considers the sentence finished.
  Future<bool> startClipSession({
    required String localeId,
    required void Function(String words, bool isFinal) onResult,
    required void Function(SpeechProblem problem) onProblem,
    Duration pauseFor,
    Duration listenFor,
    void Function(double level)? onLevel,
    void Function(String status)? onStatus,
  });

  Future<void> stop();

  Future<void> cancel();
}
