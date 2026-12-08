import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Why dictation stopped. [SpeechProblemKind.silence] is not an error: it is
/// the recogniser reporting that it heard nothing, which the UI uses to decide
/// whether to keep the session open.
enum SpeechProblemKind {
  unavailable,
  permission,
  network,
  audio,
  busy,
  language,
  server,
  silence,
  other,
}

@immutable
class SpeechProblem {
  const SpeechProblem(this.kind, this.message);

  final SpeechProblemKind kind;
  final String message;

  bool get isSilence => kind == SpeechProblemKind.silence;
}

/// Thin wrapper over `speech_to_text`, which talks to the native Android
/// `SpeechRecognizer` service. Nothing here goes through a WebView.
class SpeechService {
  SpeechService({SpeechToText? engine}) : _engine = engine ?? SpeechToText();

  final SpeechToText _engine;

  bool _ready = false;
  SpeechProblem? _initProblem;

  bool get isReady => _ready;
  SpeechProblem? get initProblem => _initProblem;
  bool get isListening => _engine.isListening;

  void Function(SpeechRecognitionResult result)? _onResult;
  void Function(double level)? _onLevel;
  void Function(SpeechProblem problem)? _onProblem;
  void Function(String status)? _onStatus;

  /// Initialises the recogniser once and reports whether the phone has a
  /// usable speech service at all.
  Future<bool> ensureReady() async {
    if (_ready) return true;
    _initProblem = null;
    try {
      _ready = await _engine.initialize(
        onError: (error) => _onProblem?.call(_mapError(error.errorMsg)),
        onStatus: (status) => _onStatus?.call(status),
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

  /// Starts a listening session. Returns false when it could not start, after
  /// reporting the reason through [onProblem].
  Future<bool> startListening({
    required String localeId,
    required void Function(SpeechRecognitionResult result) onResult,
    required void Function(SpeechProblem problem) onProblem,
    void Function(double level)? onLevel,
    void Function(String status)? onStatus,
  }) async {
    _onResult = onResult;
    _onProblem = onProblem;
    _onLevel = onLevel;
    _onStatus = onStatus;

    if (!await ensureReady()) {
      onProblem(_initProblem!);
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

    try {
      await _engine.listen(
        onResult: (result) => _onResult?.call(result),
        onSoundLevelChange: (level) => _onLevel?.call(level),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
          pauseFor: const Duration(seconds: 4),
          listenFor: const Duration(minutes: 5),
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
  Future<void> stop() async {
    try {
      await _engine.stop();
    } catch (_) {}
  }

  /// Ends the session and drops the pending result.
  Future<void> cancel() async {
    try {
      await _engine.cancel();
    } catch (_) {}
  }

  SpeechProblem _mapError(String code) {
    switch (code) {
      case 'error_no_match':
      case 'error_speech_timeout':
        return const SpeechProblem(SpeechProblemKind.silence, '');
      case 'error_permission':
      case 'error_permission_denied':
        return const SpeechProblem(
          SpeechProblemKind.permission,
          'Microphone permission is off. Allow it in Android settings, then try again.',
        );
      case 'error_network':
      case 'error_network_timeout':
        return const SpeechProblem(
          SpeechProblemKind.network,
          'The speech service needs a connection right now. Check your network and try again.',
        );
      case 'error_audio':
      case 'error_client':
        return const SpeechProblem(
          SpeechProblemKind.audio,
          'The microphone is not available. Close other apps that use it, then try again.',
        );
      case 'error_busy':
      case 'error_recognition_busy':
        return const SpeechProblem(
          SpeechProblemKind.busy,
          'The recogniser is busy. Wait a moment and tap the mic again.',
        );
      case 'error_language_not_supported':
      case 'error_language_unavailable':
        return const SpeechProblem(
          SpeechProblemKind.language,
          'This phone has no speech support for that language. Try Arabic (MSA) or English (US).',
        );
      case 'error_server':
      case 'error_server_disconnected':
      case 'error_server_timeout':
        return const SpeechProblem(
          SpeechProblemKind.server,
          'The speech service dropped its connection',
        );
      default:
        return SpeechProblem(
          SpeechProblemKind.other,
          'Speech recognition failed ($code).',
        );
    }
  }
}
