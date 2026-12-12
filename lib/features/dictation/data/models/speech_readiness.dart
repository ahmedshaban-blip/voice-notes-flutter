import 'package:speech_to_text/speech_to_text.dart';

import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

/// Whether this phone has a speech service at all, and why not when it does
/// not.
///
/// It is asked once and remembered: a phone does not grow a recogniser while
/// the app runs, and a service that never answers must not keep the app off
/// the screen.
class SpeechReadiness {
  SpeechReadiness(
    this._engine, {
    required this.mapError,
    required this.onProblem,
    required this.onStatus,
  });

  final SpeechToText _engine;

  /// The sentence for a code the phone reported.
  final SpeechProblem Function(String code) mapError;

  /// Where an error that arrives while the recogniser is opening goes.
  final void Function(SpeechProblem problem) onProblem;

  /// The plugin's own status channel.
  final void Function(String status) onStatus;

  bool _ready = false;
  SpeechProblem? _initProblem;

  bool get isReady => _ready;

  SpeechProblem? get initProblem => _initProblem;

  /// Initialises the recogniser once and reports whether the phone has a
  /// usable speech service at all.
  Future<bool> ensureReady() async {
    if (_ready) return true;
    _initProblem = null;
    try {
      _ready = await _engine.initialize(
        onError: (error) => onProblem(mapError(error.errorMsg)),
        onStatus: onStatus,
        finalTimeout: const Duration(milliseconds: 800),
      );
      if (!_ready) {
        _initProblem = const SpeechProblem(
          SpeechProblemKind.unavailable,
          'No speech recogniser on this phone. Enable Google speech services, then try again.',
        );
      }
    } catch (error) {
      _ready = false;
      _initProblem = SpeechProblem(
        SpeechProblemKind.unavailable,
        'Speech recognition could not start: $error',
      );
    }
    return _ready;
  }

  Future<List<LocaleName>> availableLocales() async {
    if (!await ensureReady()) return const <LocaleName>[];
    try {
      return await _engine.locales();
    } catch (_) {
      return const <LocaleName>[];
    }
  }
}
